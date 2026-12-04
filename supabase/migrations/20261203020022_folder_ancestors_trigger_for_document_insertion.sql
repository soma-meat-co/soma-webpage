-- ———————————————————————————————————————————————
-- INDEX: CREACIÓN DE TRIGGERS PARA LA CLOSURE TABLE
-- 
-- ———————————————————————————————————————————————

-- INDEX: trigger en folder_ancestors despues de creacion de carpeta nueva 
CREATE FUNCTION public.closure_table_after_folder_insert()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
set search_path = ''
as $$
BEGIN
    -- La carpeta consigo misma (depth 0) más los ancestros de su padre con
    -- depth + 1. En la raíz (parent_id nulo) el segundo SELECT no regresa filas.
    -- UNION ALL: no puede haber duplicados, NEW.id no es ancestro de su padre.
    INSERT INTO public.folder_ancestors(folder_id, ancestor_id, depth)
    SELECT new.id, new.id, 0

    UNION ALL

    SELECT new.id, a.ancestor_id, a.depth+1
        FROM public.folder_ancestors as a
        WHERE a.folder_id = new.parent_id;

    RETURN NEW;
END;
$$;

CREATE TRIGGER on_folder_created_update_ancestors
    AFTER INSERT ON public.folders
    FOR EACH ROW EXECUTE FUNCTION public.closure_table_after_folder_insert();

-- INDEX: trigger en folder_ancestors para update en folders(parent_id)
CREATE FUNCTION public.closure_table_after_folder_update()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
set search_path = ''
as $$
DECLARE
    v_ancestors_to_be_deleted UUID[];
BEGIN
    -- obtenemos primero los ancestros haci arriba en el arbol
    -- que se tienen que eliminar de las hijas del folder a moverse
    SELECT array_agg(a.ancestor_id)
    INTO v_ancestors_to_be_deleted
    FROM public.folder_ancestors as a
    WHERE folder_id = NEW.id
        AND ancestor_id <> NEW.id;

    -- Desconectar: el subárbol (el folder y todas sus hijas) pierde los
    -- ancestros viejos. Las filas internas del subárbol no se tocan.
    DELETE FROM public.folder_ancestors
    WHERE folder_id IN (
            SELECT subtree.folder_id
            FROM public.folder_ancestors AS subtree
            WHERE subtree.ancestor_id = NEW.id
          )
      AND ancestor_id = ANY(v_ancestors_to_be_deleted);

    -- Reconectar:
    INSERT INTO public.folder_ancestors(folder_id, ancestor_id, depth)
        SELECT sub.folder_id, sup.ancestor_id, sup.depth + sub.depth + 1
            FROM public.folder_ancestors AS sup
            CROSS JOIN public.folder_ancestors AS sub
            WHERE sup.folder_id = NEW.parent_id
              AND sub.ancestor_id = NEW.id;

    RETURN NEW;
END;
$$;

-- Solo cuando cambia parent_id. Corre después de folders_prevent_cycle
-- (BEFORE), así que un movimiento que crearía un ciclo nunca llega aquí.
CREATE TRIGGER on_folder_moved_update_ancestors
    AFTER UPDATE OF parent_id ON public.folders
    FOR EACH ROW
    WHEN (NEW.parent_id IS DISTINCT FROM OLD.parent_id)
    EXECUTE FUNCTION public.closure_table_after_folder_update();

    