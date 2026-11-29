-- ============================================================================
-- 002 - Endurecimiento y correcciones
--  * Estado de proceso: 'echo' (typo) -> 'hecho'.
--  * Correo único sin distinguir mayúsculas.
--  * usuarios.password_changed_at: invalida tokens anteriores a un cambio de contraseña.
--  * solicitudes: trazabilidad (quién creó / quién revisó y cuándo).
--  * Índices de apoyo.
-- ============================================================================

-- 1) Estado de proceso
ALTER TABLE procesos DROP CONSTRAINT IF EXISTS procesos_estado_check;
UPDATE procesos SET estado = 'hecho' WHERE estado = 'echo';
ALTER TABLE procesos
    ADD CONSTRAINT procesos_estado_check CHECK (estado IN ('hecho', 'en proceso', 'pendiente'));

-- 2) Correo único case-insensitive (falla con mensaje claro si ya hubiera duplicados)
DO $$
DECLARE
    dup TEXT;
BEGIN
    SELECT string_agg(lc, ', ') INTO dup
    FROM (
        SELECT LOWER(correo) AS lc
        FROM usuarios
        GROUP BY LOWER(correo)
        HAVING COUNT(*) > 1
    ) d;
    IF dup IS NOT NULL THEN
        RAISE EXCEPTION 'Hay correos duplicados (sin distinguir mayúsculas): %. Corrígelos y reinicia.', dup;
    END IF;
END $$;
CREATE UNIQUE INDEX IF NOT EXISTS usuarios_correo_lower_uidx ON usuarios (LOWER(correo));

-- 3) Invalidación de sesiones al cambiar contraseña
ALTER TABLE usuarios ADD COLUMN IF NOT EXISTS password_changed_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

-- 4) Trazabilidad de solicitudes
ALTER TABLE solicitudes ADD COLUMN IF NOT EXISTS creado_por UUID REFERENCES usuarios(id) ON DELETE SET NULL;
ALTER TABLE solicitudes ADD COLUMN IF NOT EXISTS revisado_por UUID REFERENCES usuarios(id) ON DELETE SET NULL;
ALTER TABLE solicitudes ADD COLUMN IF NOT EXISTS fecha_revision TIMESTAMPTZ;

-- 5) Índices
CREATE INDEX IF NOT EXISTS idx_usuarios_rol ON usuarios(rol);
CREATE INDEX IF NOT EXISTS idx_solicitudes_fecha ON solicitudes(fecha_creacion DESC);
CREATE INDEX IF NOT EXISTS idx_listas_proceso_orden ON listas(nombre_proceso, orden, created_at);
CREATE INDEX IF NOT EXISTS idx_procesos_created ON procesos(created_at DESC);
