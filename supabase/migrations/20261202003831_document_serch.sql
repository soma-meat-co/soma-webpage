-- ———————————————————————————————————————————————
-- INDEX: PERMISOS DE DOCUEMNTOS PARA USUARIOS
--  Se manejan las accesos a la tabla de Documents
--  por medio de RLS y las funciones RPC son las
--  que devuelven los id's para verificar que 
--  se muestra en la UI. 
-- ———————————————————————————————————————————————

-- INDEX: Áreas efectivas de todas las carpetas (ADR-011) — INTERNA
-- Única fuente del cálculo de herencia. Regresa un par (folder_id, area_id)
-- por cada área que aplica a una carpeta: las propias más las heredadas de
-- todos sus ancestros. Se parte de folder_areas y se baja por el árbol: cada
-- subcarpeta recibe las áreas de su padre.
-- No tiene filtro por usuario, por eso nadie puede ejecutarla directamente:
-- solo la usan funciones SECURITY DEFINER (que corren como su dueño).
-- STABLE: se evalúa una vez por consulta. UNION (no UNION ALL) termina aunque
-- exista un ciclo, porque los pares (folder_id, area_id) son finitos.
CREATE OR REPLACE FUNCTION public.all_folder_effective_areas()
RETURNS TABLE (folder_id uuid, area_id uuid)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    WITH RECURSIVE effective AS (
        SELECT folder_area.folder_id, folder_area.area_id
        FROM public.folder_areas AS folder_area

        UNION

        SELECT child.id, effective.area_id
        FROM public.folders AS child
        JOIN effective ON child.parent_id = effective.folder_id
    )
    SELECT effective.folder_id, effective.area_id FROM effective;
$$;

REVOKE EXECUTE ON FUNCTION public.all_folder_effective_areas() FROM PUBLIC, anon, authenticated;

-- INDEX: Folders legibles para el usuario (ADR-011)
-- Regresa las carpetas cuyas áreas efectivas incluyen el área del usuario.
-- SECURITY DEFINER: la política de documents la llama por cada consulta y no
-- debe depender del RLS de profiles; además es la única forma de llamar a
-- all_folder_effective_areas(). STABLE: se evalúa una vez por consulta.
CREATE OR REPLACE FUNCTION public.readable_folder_ids()
RETURNS SETOF uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT effective.folder_id
    FROM public.all_folder_effective_areas() AS effective
    JOIN public.profiles AS profile ON profile.area_id = effective.area_id
    WHERE profile.id = auth.uid();
$$;

REVOKE EXECUTE ON FUNCTION public.readable_folder_ids() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION public.readable_folder_ids() TO authenticated;

-- INDEX: Áreas efectivas de las carpetas que el usuario puede leer
-- Mismo resultado que all_folder_effective_areas(), pero solo con las
-- carpetas que comparten área con el usuario (readable_folder_ids()).
-- De esas carpetas regresa todas sus áreas efectivas, no solo la del usuario.
-- Un admin ve todas las carpetas.
CREATE OR REPLACE FUNCTION public.folder_effective_areas()
RETURNS TABLE (folder_id uuid, area_id uuid)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT effective.folder_id, effective.area_id
    FROM public.all_folder_effective_areas() AS effective
    WHERE (SELECT public.is_admin())
       OR effective.folder_id IN (SELECT public.readable_folder_ids());
$$;

REVOKE EXECUTE ON FUNCTION public.folder_effective_areas() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION public.folder_effective_areas() TO authenticated;

-- INDEX: Documentos con el área del usuario asignada directamente
-- SECURITY DEFINER: lee document_areas sin pasar por su RLS. La política de
-- document_areas consulta documents; si la política de documents consultara
-- document_areas directamente, las dos políticas se llamarían entre sí
-- (recursión infinita).
CREATE OR REPLACE FUNCTION public.area_document_ids()
RETURNS SETOF uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT document_area.document_id
    FROM public.document_areas AS document_area
    JOIN public.profiles AS profile ON profile.area_id = document_area.area_id
    WHERE profile.id = auth.uid();
$$;

REVOKE EXECUTE ON FUNCTION public.area_document_ids() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION public.area_document_ids() TO authenticated;

-- INDEX: RLS de lectura en documents
-- Un usuario lee un documento si es admin, si el documento vive en una carpeta
-- legible (herencia) o si el documento tiene asignada el área del usuario.
DROP POLICY IF EXISTS "documents_select" ON documents;

CREATE POLICY "documents_select" ON documents
FOR SELECT TO authenticated
USING (
    (SELECT public.is_admin())
    OR folder_id IN (SELECT public.readable_folder_ids())
    OR id IN (SELECT public.area_document_ids())
);

-- INDEX: RLS de lectura en folder_areas
-- Mismo alcance que folder_effective_areas(): el usuario ve las áreas de las
-- carpetas que comparten área con él. Un admin ve todas.
DROP POLICY IF EXISTS "folder_areas_select" ON folder_areas;

CREATE POLICY "folder_areas_select" ON folder_areas
FOR SELECT TO authenticated
USING (
    (SELECT public.is_admin())
    OR folder_id IN (SELECT public.readable_folder_ids())
);

-- INDEX: RLS de lectura en document_areas
-- El usuario ve las áreas de los documentos que puede leer. La subconsulta a
-- documents aplica su RLS, que solo usa funciones SECURITY DEFINER, así que
-- no vuelve a consultar document_areas con RLS (sin recursión).
DROP POLICY IF EXISTS "document_areas_select" ON document_areas;

CREATE POLICY "document_areas_select" ON document_areas
FOR SELECT TO authenticated
USING (
    (SELECT public.is_admin())
    OR document_id IN (SELECT document.id FROM public.documents AS document)
);

-- INDEX: Folders visibles para el usuario
-- Una carpeta es visible si es legible, si contiene un documento con el área
-- del usuario asignada directamente, o si es ancestro de alguna de ellas.
-- Los ancestros se muestran para poder navegar desde la raíz; su contenido
-- sigue filtrado por la política de documents y por esta misma política.
-- UNION (no UNION ALL) termina aunque exista un ciclo.
CREATE OR REPLACE FUNCTION public.visible_folder_ids()
RETURNS SETOF uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    WITH RECURSIVE visible AS (
        SELECT seed.id
        FROM (
            SELECT readable.id
            FROM public.readable_folder_ids() AS readable(id)

            UNION

            SELECT document.folder_id
            FROM public.documents AS document
            JOIN public.document_areas AS document_area ON document_area.document_id = document.id
            JOIN public.profiles AS profile ON profile.area_id = document_area.area_id
            WHERE profile.id = auth.uid()
              AND document.folder_id IS NOT NULL
        ) AS seed

        UNION

        SELECT folder.parent_id
        FROM public.folders AS folder
        JOIN visible ON folder.id = visible.id
        WHERE folder.parent_id IS NOT NULL
    )
    SELECT id FROM visible;
$$;

REVOKE EXECUTE ON FUNCTION public.visible_folder_ids() FROM PUBLIC, anon;
GRANT  EXECUTE ON FUNCTION public.visible_folder_ids() TO authenticated;

-- INDEX: RLS de lectura en folders
DROP POLICY IF EXISTS "folders_select" ON folders;

CREATE POLICY "folders_select" ON folders
FOR SELECT TO authenticated
USING (
    (SELECT public.is_admin())
    OR id IN (SELECT public.visible_folder_ids())
);

-- INDEX: get_folder_documents con folder_effective_areas (ADR-011)
-- Misma firma y resultado que en 20261124120000_get_folder_documents_rpc.sql.
-- Cambia solo de dónde salen las áreas heredadas: ahora de
-- folder_effective_areas(), la misma fuente que decide la lectura.
-- La ruta (breadcrumb) se sigue calculando aquí recorriendo los ancestros.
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
        FROM public.folder_effective_areas() AS effective
        JOIN public.areas AS area ON area.id = effective.area_id
        WHERE effective.folder_id = p_folder_id;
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

-- INDEX: get_documents_by_ids con folder_effective_areas (ADR-011)
-- Misma firma y resultado que en 20261126120000_get_documents_by_ids_rpc.sql.
-- Las áreas heredadas de cada documento son las efectivas de su carpeta.
-- MATERIALIZED: folder_effective_areas() se evalúa una sola vez, no una vez
-- por documento.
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
    ),
    effective AS MATERIALIZED (
        SELECT folder_id, area_id
        FROM public.folder_effective_areas()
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
                        -- carpeta no hereda nada.
                        SELECT area.name
                        FROM effective
                        JOIN public.areas AS area ON area.id = effective.area_id
                        WHERE effective.folder_id = requested.folder_id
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
