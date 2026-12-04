-- ———————————————————————————————————————————————
-- INDEX: LECTURA POR ÁREAS CON folder_ancestors
--  ADR-013. Las funciones de lectura dejan de
--  recorrer el árbol con CTEs recursivas y usan
--  la closure table: joins con índices cuyo costo
--  depende de lo que el usuario puede ver, no del
--  tamaño del árbol.
--  Las políticas RLS no cambian: llaman a estas
--  funciones por nombre.
-- ———————————————————————————————————————————————

-- INDEX: Folders legibles para el usuario (ADR-011, ADR-013)
-- Área del usuario → carpetas con esa área asignada (folder_areas_area_id_idx)
-- → todo lo que cuelga de ellas, incluidas ellas mismas por su fila con
-- depth 0 (ancestors_on_folders_idx).
-- Puede regresar una carpeta repetida si hereda el área de dos ancestros;
-- quien la usa con IN no se ve afectado.
CREATE OR REPLACE FUNCTION public.readable_folder_ids()
RETURNS SETOF uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT ancestor.folder_id
    FROM public.profiles AS profile
    JOIN public.folder_areas AS folder_area ON folder_area.area_id = profile.area_id
    JOIN public.folder_ancestors AS ancestor ON ancestor.ancestor_id = folder_area.folder_id
    WHERE profile.id = auth.uid();
$$;

-- INDEX: Áreas efectivas de una carpeta (ADR-011, ADR-013)
-- Cambia de firma: antes regresaba todos los pares (folder_id, area_id)
-- visibles; ahora recibe la carpeta y regresa sus áreas propias y heredadas.
-- CREATE OR REPLACE no puede cambiar parámetros ni tipo de retorno, por eso
-- se borra la versión anterior.
DROP FUNCTION IF EXISTS public.folder_effective_areas();

-- Ancestros de la carpeta (PK de folder_ancestors), incluida ella misma, y las
-- áreas asignadas a cada uno. Solo si el usuario puede leer la carpeta o es
-- admin; si no, no regresa nada. Carpeta nula (raíz): no regresa nada.
CREATE OR REPLACE FUNCTION public.folder_effective_areas(p_folder_id uuid)
RETURNS SETOF uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT DISTINCT folder_area.area_id
    FROM public.folder_ancestors AS ancestor
    JOIN public.folder_areas AS folder_area ON folder_area.folder_id = ancestor.ancestor_id
    WHERE ancestor.folder_id = p_folder_id
      AND (
          (SELECT public.is_admin())
          OR p_folder_id IN (SELECT public.readable_folder_ids())
      );
$$;

REVOKE EXECUTE ON FUNCTION public.folder_effective_areas(uuid) FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION public.folder_effective_areas(uuid) TO authenticated;

-- INDEX: Folders visibles para el usuario (ADR-013)
-- Misma semilla que antes: carpetas legibles y carpetas con un documento que
-- tiene el área del usuario asignada directamente. Los ancestros (camino de
-- navegación) salen de folder_ancestors en lugar de una CTE hacia arriba; la
-- semilla también queda incluida por su fila con depth 0.
CREATE OR REPLACE FUNCTION public.visible_folder_ids()
RETURNS SETOF uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT ancestor.ancestor_id
    FROM public.folder_ancestors AS ancestor
    WHERE ancestor.folder_id IN (
        SELECT readable.id
        FROM public.readable_folder_ids() AS readable(id)

        UNION

        SELECT document.folder_id
        FROM public.documents AS document
        JOIN public.document_areas AS document_area ON document_area.document_id = document.id
        JOIN public.profiles AS profile ON profile.area_id = document_area.area_id
        WHERE profile.id = auth.uid()
          AND document.folder_id IS NOT NULL
    );
$$;

-- INDEX: get_folder_documents con folder_effective_areas(p_folder_id)
-- Misma firma y resultado. Cambia solo el paso 3 (áreas heredadas).
-- La ruta (breadcrumb) se queda con su CTE hacia arriba: recorre O(profundidad)
-- desde una sola carpeta y la función es SECURITY INVOKER, así que no puede
-- leer folder_ancestors.
CREATE OR REPLACE FUNCTION public.get_folder_documents(p_folder_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
    v_folder_ids     uuid[];
    v_document_ids   uuid[];
    -- Áreas efectivas de la carpeta actual: las hereda todo su contenido.
    v_inherited_tags text[] := '{}';
    -- Carpeta actual y ancestros, de la raíz hacia abajo (breadcrumb).
    v_path           jsonb  := '[]'::jsonb;
    v_folders        jsonb;
    v_documents      jsonb;
BEGIN
    IF NOT public.can_access_documents() THEN
        RAISE EXCEPTION 'Sin acceso a documentos'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    -- 1. Qué folders y documentos son hijos directos.
    -- La raíz y un folder concreto van en ramas separadas para que Postgres use
    -- los índices: `IS NULL` y `=` sí los usan; `IS NOT DISTINCT FROM` no.
    IF p_folder_id IS NULL THEN
        SELECT array_agg(id) INTO v_folder_ids
        FROM public.folders
        WHERE parent_id IS NULL;

        SELECT array_agg(id) INTO v_document_ids
        FROM public.documents
        WHERE folder_id IS NULL
          AND deleted_at IS NULL        -- sin soft delete
          AND uploaded_at IS NOT NULL;  -- subida confirmada
        -- En la raíz no hay nada que heredar ni ruta.
    ELSE
        SELECT array_agg(id) INTO v_folder_ids
        FROM public.folders
        WHERE parent_id = p_folder_id;

        SELECT array_agg(id) INTO v_document_ids
        FROM public.documents
        WHERE folder_id = p_folder_id
          AND deleted_at IS NULL        -- sin soft delete
          AND uploaded_at IS NOT NULL;  -- subida confirmada

        -- 2. Ruta: la carpeta actual y sus ancestros. `depth` cuenta niveles
        -- hacia arriba (0 = carpeta actual) y ordena la ruta de la raíz hacia
        -- abajo. CYCLE corta si hubiera un ciclo.
        WITH RECURSIVE ancestors AS (
            SELECT id, parent_id, folder_name, 0 AS depth
            FROM public.folders
            WHERE id = p_folder_id

            UNION ALL

            SELECT parent_folder.id, parent_folder.parent_id, parent_folder.folder_name, ancestors.depth + 1
            FROM public.folders AS parent_folder
            JOIN ancestors ON parent_folder.id = ancestors.parent_id
        ) CYCLE id SET is_cycle USING visited_ids
        SELECT COALESCE(
            jsonb_agg(
                jsonb_build_object('id', ancestors.id, 'folder_name', ancestors.folder_name)
                ORDER BY ancestors.depth DESC
            ),
            '[]'::jsonb
        )
        INTO v_path
        FROM ancestors
        WHERE NOT ancestors.is_cycle;

        -- 3. Áreas heredadas: las efectivas de la carpeta actual.
        SELECT COALESCE(array_agg(DISTINCT area.name), '{}')
        INTO v_inherited_tags
        FROM public.folder_effective_areas(p_folder_id) AS effective(area_id)
        JOIN public.areas AS area ON area.id = effective.area_id;
    END IF;

    -- 4. Armar el JSON. Los tags de cada elemento son sus áreas propias UNION
    -- las heredadas; UNION quita repetidos (ej. la misma área propia y heredada).
    SELECT COALESCE(
        jsonb_agg(
            jsonb_build_object(
                'id',          child_folder.id,
                'folder_name', child_folder.folder_name,
                'parent_id',   child_folder.parent_id,
                'tags',        to_jsonb(ARRAY(
                    SELECT tag FROM (
                        SELECT area.name AS tag
                        FROM public.folder_areas AS folder_area
                        JOIN public.areas AS area ON area.id = folder_area.area_id
                        WHERE folder_area.folder_id = child_folder.id

                        UNION

                        SELECT unnest(v_inherited_tags)
                    ) AS folder_tags
                    ORDER BY tag
                ))
            )
            ORDER BY child_folder.folder_name
        ),
        '[]'::jsonb
    )
    INTO v_folders
    FROM public.folders AS child_folder
    WHERE child_folder.id = ANY(v_folder_ids);

    SELECT COALESCE(
        jsonb_agg(
            jsonb_build_object(
                'id',          document.id,
                'name',        document.name,
                'description', document.description,
                'file_type',   document.file_type,
                'file_size',   document.file_size,
                'uploaded_at', document.uploaded_at,
                'folder_id',   document.folder_id,
                'tags',        to_jsonb(ARRAY(
                    SELECT tag FROM (
                        SELECT area.name AS tag
                        FROM public.document_areas AS document_area
                        JOIN public.areas AS area ON area.id = document_area.area_id
                        WHERE document_area.document_id = document.id

                        UNION

                        SELECT unnest(v_inherited_tags)
                    ) AS document_tags
                    ORDER BY tag
                ))
            )
            ORDER BY document.name
        ),
        '[]'::jsonb
    )
    INTO v_documents
    FROM public.documents AS document
    WHERE document.id = ANY(v_document_ids);

    RETURN jsonb_build_object(
        'path',      v_path,
        'folders',   v_folders,
        'documents', v_documents
    );
END;
$$;

-- INDEX: get_documents_by_ids con folder_effective_areas(folder_id)
-- Misma firma y resultado. Ya no materializa las áreas de todas las carpetas:
-- pide solo las de la carpeta de cada documento (máximo uno por documento
-- reciente, búsqueda directa en índices).
CREATE OR REPLACE FUNCTION public.get_documents_by_ids(p_document_ids uuid[])
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
    v_documents jsonb;
BEGIN
    IF NOT public.can_access_documents() THEN
        RAISE EXCEPTION 'Sin acceso a documentos'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    WITH requested AS (
        -- WITH ORDINALITY numera los ids en el orden en que llegaron, para
        -- regresar los documentos en ese mismo orden (el más reciente primero).
        -- El join con la llave primaria descarta los ids que no existen.
        SELECT
            document.id,
            document.name,
            document.description,
            document.file_type,
            document.file_size,
            document.uploaded_at,
            document.folder_id,
            requested_id.sort_order
        FROM unnest(p_document_ids) WITH ORDINALITY AS requested_id(id, sort_order)
        JOIN public.documents AS document ON document.id = requested_id.id
        WHERE document.deleted_at IS NULL        -- sin soft delete
          AND document.uploaded_at IS NOT NULL   -- subida confirmada
    )
    SELECT COALESCE(
        jsonb_agg(
            jsonb_build_object(
                'id',          requested.id,
                'name',        requested.name,
                'description', requested.description,
                'file_type',   requested.file_type,
                'file_size',   requested.file_size,
                'uploaded_at', requested.uploaded_at,
                'folder_id',   requested.folder_id,
                'tags',        to_jsonb(ARRAY(
                    SELECT tag FROM (
                        -- Áreas propias del documento.
                        SELECT area.name AS tag
                        FROM public.document_areas AS document_area
                        JOIN public.areas AS area ON area.id = document_area.area_id
                        WHERE document_area.document_id = requested.id

                        UNION

                        -- Áreas efectivas de su carpeta. Un documento sin
                        -- carpeta (folder_id nulo) no hereda nada.
                        SELECT area.name
                        FROM public.folder_effective_areas(requested.folder_id) AS effective(area_id)
                        JOIN public.areas AS area ON area.id = effective.area_id
                    ) AS document_tags
                    ORDER BY tag
                ))
            )
            ORDER BY requested.sort_order
        ),
        '[]'::jsonb
    )
    INTO v_documents
    FROM requested;

    RETURN v_documents;
END;
$$;

-- INDEX: Se elimina all_folder_effective_areas()
-- Ya nadie la usa: readable_folder_ids() y folder_effective_areas() leen
-- folder_ancestors. Va al final, después de reescribir a quienes la llamaban.
DROP FUNCTION IF EXISTS public.all_folder_effective_areas();
