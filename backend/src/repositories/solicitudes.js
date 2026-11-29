'use strict';

// El binario (archivo_data) nunca se incluye en listados: solo un indicador `tiene_archivo`.
const LIST_COLUMNS = `id, nombre_tienda, direccion, justificacion, estado,
  archivo_content_type, archivo_nombre_original, (archivo_data IS NOT NULL) AS tiene_archivo,
  fecha_creacion, creado_por, revisado_por, fecha_revision`;

const solicitudes = {
  async list(db) {
    const { rows } = await db.query(
      `SELECT ${LIST_COLUMNS} FROM solicitudes ORDER BY fecha_creacion DESC`,
    );
    return rows;
  },

  async findById(db, id) {
    const { rows } = await db.query(`SELECT ${LIST_COLUMNS} FROM solicitudes WHERE id = $1`, [id]);
    return rows[0] || null;
  },

  async getFile(db, id) {
    const { rows } = await db.query(
      `SELECT archivo_data, archivo_content_type, archivo_nombre_original
         FROM solicitudes WHERE id = $1`,
      [id],
    );
    return rows[0] || null;
  },

  async create(db, s) {
    const { rows } = await db.query(
      `INSERT INTO solicitudes
         (id, nombre_tienda, direccion, justificacion, estado,
          archivo_data, archivo_content_type, archivo_nombre_original, creado_por)
       VALUES ($1, $2, $3, $4, 'pendiente', $5, $6, $7, $8)
       RETURNING ${LIST_COLUMNS}`,
      [
        s.id,
        s.nombreTienda,
        s.direccion,
        s.justificacion,
        s.archivoData ?? null,
        s.archivoMime ?? null,
        s.archivoNombre ?? null,
        s.creadoPor ?? null,
      ],
    );
    return rows[0];
  },

  async updateEstado(db, id, estado, revisadoPor) {
    const { rows } = await db.query(
      `UPDATE solicitudes
          SET estado = $1, revisado_por = $2, fecha_revision = NOW()
        WHERE id = $3
        RETURNING ${LIST_COLUMNS}`,
      [estado, revisadoPor, id],
    );
    return rows[0] || null;
  },

  async remove(db, id) {
    const { rowCount } = await db.query('DELETE FROM solicitudes WHERE id = $1', [id]);
    return rowCount > 0;
  },
};

module.exports = solicitudes;
