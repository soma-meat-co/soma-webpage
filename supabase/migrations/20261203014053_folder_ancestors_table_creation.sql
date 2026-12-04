-- ———————————————————————————————————————————————
--     INDEX: Se crea la tabla folder_ancestors
--  Closure table (ADR-013): una fila por cada par
--  (carpeta, ancestro), incluida la carpeta consigo
--  misma con depth 0. Evita recorrer el árbol con
--  CTEs recursivas en cada consulta.
-- ———————————————————————————————————————————————

CREATE TABLE IF NOT EXISTS public.folder_ancestors (
    folder_id       UUID NOT NULL REFERENCES public.folders(id) ON DELETE CASCADE,
    ancestor_id     UUID NOT NULL REFERENCES public.folders(id) ON DELETE CASCADE,
    depth           INT  NOT NULL CHECK (depth >= 0),
    PRIMARY KEY (folder_id, ancestor_id)
);

-- INDEX: INDICE DE ANCESTORS_ON_FOLDERS
CREATE INDEX IF NOT EXISTS ancestors_on_folders_idx ON public.folder_ancestors (ancestor_id, folder_id);

-- INDEX: RLS de folder_ancestors
ALTER TABLE public.folder_ancestors ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.folder_ancestors FROM anon, authenticated;

-- INDEX: Indice para folder_areas(area_id)
CREATE INDEX IF NOT EXISTS folder_areas_area_id_idx ON public.folder_areas (area_id);
-- INDEX: Indice para document_areas(area_id)
CREATE INDEX IF NOT EXISTS document_areas_area_id_idx ON public.document_areas (area_id);
