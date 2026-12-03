-- ———————————————————————————————————————————————
--        TITLE: SEED LOCAL
--  Solo corre en local, después de cada `npx supabase db reset`.
--  Nunca se aplica a producción. No poner valores de producción aquí.
-- ———————————————————————————————————————————————

-- INDEX: Vault secrets para el cron `hard-delete-documents`
-- `secret_key`: reemplaza <LOCAL_SECRET_KEY> por la "Secret key" que muestra
-- `npx supabase status`. No se commitea el valor real (GitHub push protection).
--
-- Si el cron no llega a la función: el cron corre dentro del contenedor de
-- Postgres, donde 127.0.0.1 es el propio contenedor. Revisa la respuesta con
--   SELECT * FROM net._http_response ORDER BY created DESC LIMIT 1;
-- y si `error_msg` dice "connection refused", cambia la URL por:
--   SELECT vault.create_secret('http://host.docker.internal:54321', 'project_url');
SELECT vault.create_secret('http://127.0.0.1:54321', 'project_url');
SELECT vault.create_secret('<LOCAL_SECRET_KEY>', 'secret_key');


-- ———————————————————————————————————————————————
--   DATOS DE PRUEBA: LECTURA POR ÁREAS (ADR-011)
--  Usuarios, áreas, carpetas y documentos para probar
--  documents_select, folders_select, folder_areas_select,
--  document_areas_select, la herencia de áreas y el
--  botón "Eliminar" (solo admin).
--
--  Los file_path son keys falsas: no existen en R2.
--  "Ver" y "Descargar" pasan la validación de la base
--  y registran el acceso, pero R2 responde 404.
--
--  Contraseña de todos los usuarios: password123
--    admin@soma.test       admin, sin área
--    calidad@soma.test     user, área Calidad
--    produccion@soma.test  user, área Producción
--
--  Árbol (entre corchetes, áreas propias de la carpeta):
--    Calidad [Calidad]
--      Auditorías                  hereda Calidad
--        2026                      hereda Calidad (2 niveles)
--    Operaciones                   sin área
--      Producción [Producción]
--      Compartida [Calidad, Producción]
--    Finanzas [Finanzas]
--      Reportes                    hereda Finanzas
--
--  Documentos y quién los ve (el admin ve todos):
--    Manual HACCP               Calidad/                    calidad
--    Auditoría interna Q1       Calidad/Auditorías/         calidad (herencia)
--    Checklist auditoría 2026   Calidad/Auditorías/2026/    calidad (herencia profunda)
--    Procedimiento de corte     Operaciones/Producción/     produccion
--    Plan de limpieza           Operaciones/Compartida/     calidad y produccion
--    Horarios de planta         Operaciones/                solo admin
--    Política de inocuidad      Finanzas/Reportes/          calidad (área propia del documento)
--    Presupuesto 2027           Finanzas/                   solo admin
--    Brand Book v3.0            raíz                        produccion (área propia del documento)
--    Organigrama                raíz                        solo admin
--
--  Carpetas visibles en la navegación:
--    calidad:    Calidad, Auditorías, 2026, Operaciones (camino a Compartida),
--                Compartida, Finanzas y Reportes (camino a Política de inocuidad).
--                No ve: Producción.
--    produccion: Operaciones (camino), Producción, Compartida.
--                No ve: Calidad, Auditorías, 2026, Finanzas, Reportes.
--
--  Tags: en las carpetas de paso (Operaciones, Finanzas, Reportes para calidad)
--  folder_areas no deja leer sus áreas, así que esas filas se ven sin tags.
-- ———————————————————————————————————————————————

-- INDEX: Áreas
INSERT INTO public.areas (id, name) VALUES
    ('20000000-0000-0000-0000-000000000001', 'Calidad'),
    ('20000000-0000-0000-0000-000000000002', 'Producción'),
    ('20000000-0000-0000-0000-000000000003', 'Finanzas');

-- INDEX: Usuarios
-- El trigger on_auth_user_created crea su fila en profiles. auth.identities
-- es necesario para que GoTrue acepte el login con email y contraseña.
INSERT INTO auth.users (
    instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, email_change, email_change_token_new, recovery_token
)
SELECT
    '00000000-0000-0000-0000-000000000000',
    seed_user.id,
    'authenticated',
    'authenticated',
    seed_user.email,
    extensions.crypt('password123', extensions.gen_salt('bf')),
    now(),
    '{"provider": "email", "providers": ["email"]}'::jsonb,
    jsonb_build_object('nombre', seed_user.nombre, 'apellido_paterno', 'Prueba'),
    now(),
    now(),
    '', '', '', ''
FROM (VALUES
    ('10000000-0000-0000-0000-000000000001'::uuid, 'admin@soma.test',      'Admin'),
    ('10000000-0000-0000-0000-000000000002'::uuid, 'calidad@soma.test',    'Calidad'),
    ('10000000-0000-0000-0000-000000000003'::uuid, 'produccion@soma.test', 'Producción')
) AS seed_user(id, email, nombre);

INSERT INTO auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
SELECT
    gen_random_uuid(),
    auth_user.id,
    auth_user.id::text,
    jsonb_build_object('sub', auth_user.id::text, 'email', auth_user.email, 'email_verified', true),
    'email',
    now(),
    now(),
    now()
FROM auth.users AS auth_user
WHERE auth_user.email LIKE '%@soma.test';

-- Rol y área. activated_at: ya tienen contraseña, cuentan como activados.
UPDATE public.profiles SET role = 'admin', activated_at = now()
WHERE id = '10000000-0000-0000-0000-000000000001';

UPDATE public.profiles SET area_id = '20000000-0000-0000-0000-000000000001', activated_at = now()
WHERE id = '10000000-0000-0000-0000-000000000002';

UPDATE public.profiles SET area_id = '20000000-0000-0000-0000-000000000002', activated_at = now()
WHERE id = '10000000-0000-0000-0000-000000000003';

-- INDEX: Carpetas
-- Padres antes que hijas (FK de parent_id).
INSERT INTO public.folders (id, parent_id, folder_name, created_by) VALUES
    ('30000000-0000-0000-0000-000000000001', NULL,                                   'Calidad',     '10000000-0000-0000-0000-000000000001'),
    ('30000000-0000-0000-0000-000000000002', '30000000-0000-0000-0000-000000000001', 'Auditorías',  '10000000-0000-0000-0000-000000000001'),
    ('30000000-0000-0000-0000-000000000003', '30000000-0000-0000-0000-000000000002', '2026',        '10000000-0000-0000-0000-000000000001'),
    ('30000000-0000-0000-0000-000000000004', NULL,                                   'Operaciones', '10000000-0000-0000-0000-000000000001'),
    ('30000000-0000-0000-0000-000000000005', '30000000-0000-0000-0000-000000000004', 'Producción',  '10000000-0000-0000-0000-000000000001'),
    ('30000000-0000-0000-0000-000000000006', '30000000-0000-0000-0000-000000000004', 'Compartida',  '10000000-0000-0000-0000-000000000001'),
    ('30000000-0000-0000-0000-000000000007', NULL,                                   'Finanzas',    '10000000-0000-0000-0000-000000000001'),
    ('30000000-0000-0000-0000-000000000008', '30000000-0000-0000-0000-000000000007', 'Reportes',    '10000000-0000-0000-0000-000000000001');

INSERT INTO public.folder_areas (folder_id, area_id) VALUES
    ('30000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001'),  -- Calidad      → Calidad
    ('30000000-0000-0000-0000-000000000005', '20000000-0000-0000-0000-000000000002'),  -- Producción   → Producción
    ('30000000-0000-0000-0000-000000000006', '20000000-0000-0000-0000-000000000001'),  -- Compartida   → Calidad
    ('30000000-0000-0000-0000-000000000006', '20000000-0000-0000-0000-000000000002'),  -- Compartida   → Producción
    ('30000000-0000-0000-0000-000000000007', '20000000-0000-0000-0000-000000000003');  -- Finanzas     → Finanzas

-- INDEX: Documentos
-- uploaded_at con valor = subida confirmada (si no, los RPCs no los listan).
INSERT INTO public.documents (id, name, description, file_path, file_type, file_size, uploaded_by, uploaded_at, folder_id) VALUES
    ('40000000-0000-0000-0000-000000000001', 'Manual HACCP',             'Prueba: área de la carpeta',                'documents/40000000-0000-0000-0000-000000000001.pdf', 'application/pdf', 524288,  '10000000-0000-0000-0000-000000000001', now(), '30000000-0000-0000-0000-000000000001'),
    ('40000000-0000-0000-0000-000000000002', 'Auditoría interna Q1',     'Prueba: herencia de un nivel',              'documents/40000000-0000-0000-0000-000000000002.pdf', 'application/pdf', 262144,  '10000000-0000-0000-0000-000000000001', now(), '30000000-0000-0000-0000-000000000002'),
    ('40000000-0000-0000-0000-000000000003', 'Checklist auditoría 2026', 'Prueba: herencia de dos niveles',           'documents/40000000-0000-0000-0000-000000000003.pdf', 'application/pdf', 131072,  '10000000-0000-0000-0000-000000000001', now(), '30000000-0000-0000-0000-000000000003'),
    ('40000000-0000-0000-0000-000000000004', 'Procedimiento de corte',   'Prueba: carpeta de Producción',             'documents/40000000-0000-0000-0000-000000000004.pdf', 'application/pdf', 393216,  '10000000-0000-0000-0000-000000000001', now(), '30000000-0000-0000-0000-000000000005'),
    ('40000000-0000-0000-0000-000000000005', 'Plan de limpieza',         'Prueba: carpeta con dos áreas',             'documents/40000000-0000-0000-0000-000000000005.pdf', 'application/pdf', 196608,  '10000000-0000-0000-0000-000000000001', now(), '30000000-0000-0000-0000-000000000006'),
    ('40000000-0000-0000-0000-000000000006', 'Horarios de planta',       'Prueba: carpeta sin área, solo admin',      'documents/40000000-0000-0000-0000-000000000006.pdf', 'application/pdf', 65536,   '10000000-0000-0000-0000-000000000001', now(), '30000000-0000-0000-0000-000000000004'),
    ('40000000-0000-0000-0000-000000000007', 'Política de inocuidad',    'Prueba: área propia en carpeta ajena',      'documents/40000000-0000-0000-0000-000000000007.pdf', 'application/pdf', 327680,  '10000000-0000-0000-0000-000000000001', now(), '30000000-0000-0000-0000-000000000008'),
    ('40000000-0000-0000-0000-000000000008', 'Presupuesto 2027',         'Prueba: área que ningún usuario tiene',     'documents/40000000-0000-0000-0000-000000000008.pdf', 'application/pdf', 98304,   '10000000-0000-0000-0000-000000000001', now(), '30000000-0000-0000-0000-000000000007'),
    ('40000000-0000-0000-0000-000000000009', 'Brand Book v3.0',          'Prueba: raíz con área propia',              'documents/40000000-0000-0000-0000-000000000009.pdf', 'application/pdf', 4194304, '10000000-0000-0000-0000-000000000001', now(), NULL),
    ('40000000-0000-0000-0000-000000000010', 'Organigrama',              'Prueba: raíz sin área, solo admin',         'documents/40000000-0000-0000-0000-000000000010.pdf', 'application/pdf', 49152,   '10000000-0000-0000-0000-000000000001', now(), NULL);

-- Áreas propias de documentos (además de las que heredan de su carpeta).
INSERT INTO public.document_areas (document_id, area_id) VALUES
    ('40000000-0000-0000-0000-000000000007', '20000000-0000-0000-0000-000000000001'),  -- Política de inocuidad → Calidad
    ('40000000-0000-0000-0000-000000000009', '20000000-0000-0000-0000-000000000002');  -- Brand Book v3.0       → Producción
