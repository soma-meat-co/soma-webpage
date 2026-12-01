-- ——————————————————————————————————————————————————————————————
-- Privilegios de tabla para usuarios autenticados
-- ——————————————————————————————————————————————————————————————

-- El proyecto remoto no otorga privilegios por defecto a las tablas nuevas de
-- `public` (el stack local sí), así que en producción `authenticated` recibía
-- "permission denied for table" antes de llegar a RLS.
--
-- El grant solo deja que el rol llegue a la tabla; las políticas RLS de cada
-- tabla siguen decidiendo qué filas puede leer o modificar.
-- `document_access_log` ya tiene su grant en 20261126140000_document_access_log.sql.
grant select, insert, update, delete on public.areas          to authenticated;
grant select, insert, update, delete on public.documents      to authenticated;
grant select, insert, update, delete on public.document_areas to authenticated;
grant select, insert, update, delete on public.folders        to authenticated;
grant select, insert, update, delete on public.folder_areas   to authenticated;
