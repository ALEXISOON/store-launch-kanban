-- ============================================================================
-- 001 - Esquema inicial (línea base)
-- Idéntico al esquema histórico (schema.sql de v2) para que las bases de datos
-- ya existentes se reconozcan sin cambios. Todo es idempotente (IF NOT EXISTS).
-- ============================================================================

CREATE TABLE IF NOT EXISTS usuarios (
    id UUID PRIMARY KEY,
    nombre VARCHAR(100) NOT NULL,
    apellido VARCHAR(100) NOT NULL,
    correo VARCHAR(150) UNIQUE NOT NULL,
    contrasena VARCHAR(255) NOT NULL,
    rol VARCHAR(50) NOT NULL CHECK (rol IN (
        'SWT', 'Cont', 'Supervisor', 'A.R', 'CX', 'SIR', 'SD', 'Op',
        'SD_USER', 'A.R_USER', 'SWT_USER', 'Cont_USER', 'CX_USER', 'SIR_USER'
    )),
    ciudad VARCHAR(100) NOT NULL CHECK (ciudad IN (
        'Quito', 'Calderón', 'Tumbaco', 'Pomasqui', 'Centro Historico'
    )),
    area VARCHAR(100) NOT NULL CHECK (area IN (
        'Ventas', 'Marketing', 'TI', 'Recursos Humanos', 'Operaciones'
    )),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS solicitudes (
    id UUID PRIMARY KEY,
    nombre_tienda VARCHAR(150) NOT NULL,
    direccion TEXT NOT NULL,
    justificacion TEXT NOT NULL,
    estado VARCHAR(30) DEFAULT 'pendiente' CHECK (estado IN ('pendiente', 'aprobada', 'rechazada', 'en revisión')),
    archivo_data BYTEA,
    archivo_content_type VARCHAR(120),
    archivo_nombre_original VARCHAR(255),
    fecha_creacion TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS procesos (
    id UUID PRIMARY KEY,
    nombre_proceso VARCHAR(150) UNIQUE NOT NULL,
    fecha_inicio TIMESTAMPTZ NOT NULL,
    fecha_fin TIMESTAMPTZ NOT NULL,
    estado VARCHAR(30) DEFAULT 'pendiente' CHECK (estado IN ('echo', 'en proceso', 'pendiente')),
    descripcion TEXT DEFAULT '',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS listas (
    id UUID PRIMARY KEY,
    nombre_proceso VARCHAR(150) NOT NULL REFERENCES procesos(nombre_proceso) ON UPDATE CASCADE ON DELETE CASCADE,
    titulo VARCHAR(150) NOT NULL,
    orden INT DEFAULT 0,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS tarjetas (
    id UUID PRIMARY KEY,
    nombre_proceso VARCHAR(150) NOT NULL REFERENCES procesos(nombre_proceso) ON UPDATE CASCADE ON DELETE CASCADE,
    id_lista UUID NOT NULL REFERENCES listas(id) ON DELETE CASCADE,
    titulo VARCHAR(255) NOT NULL,
    descripcion TEXT DEFAULT '',
    miembro TEXT DEFAULT '',
    tarea TEXT DEFAULT '',
    tiempo VARCHAR(100) DEFAULT '',
    fecha_inicio TIMESTAMPTZ,
    fecha_vencimiento TIMESTAMPTZ,
    estado VARCHAR(30) DEFAULT 'pendiente' CHECK (estado IN ('pendiente', 'en_progreso', 'hecho')),
    fecha_completado TIMESTAMPTZ,
    tienda_asignada VARCHAR(150) DEFAULT '',
    descripcion_tienda TEXT DEFAULT '',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS graficas (
    id UUID PRIMARY KEY,
    nombre_proceso VARCHAR(150) NOT NULL REFERENCES procesos(nombre_proceso) ON UPDATE CASCADE ON DELETE CASCADE,
    tipo_grafica VARCHAR(100) NOT NULL,
    filtro VARCHAR(100) NOT NULL,
    periodo VARCHAR(100) DEFAULT 'Semana pasada',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_listas_proceso ON listas(nombre_proceso);
CREATE INDEX IF NOT EXISTS idx_tarjetas_proceso ON tarjetas(nombre_proceso);
CREATE INDEX IF NOT EXISTS idx_tarjetas_lista ON tarjetas(id_lista);
CREATE INDEX IF NOT EXISTS idx_graficas_proceso ON graficas(nombre_proceso);
