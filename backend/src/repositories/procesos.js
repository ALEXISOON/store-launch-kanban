'use strict';

const procesos = {
  async list(db) {
    const { rows } = await db.query('SELECT * FROM procesos ORDER BY created_at DESC');
    return rows;
  },

  async findByName(db, nombre) {
    const { rows } = await db.query('SELECT * FROM procesos WHERE nombre_proceso = $1', [nombre]);
    return rows[0] || null;
  },

  async create(db, p) {
    const { rows } = await db.query(
      `INSERT INTO procesos (id, nombre_proceso, fecha_inicio, fecha_fin, estado)
       VALUES ($1, $2, $3, $4, $5)
       RETURNING *`,
      [p.id, p.nombre, p.fechaInicio, p.fechaFin, p.estado || 'pendiente'],
    );
    return rows[0];
  },

  /**
   * Actualización parcial. Si cambia `nombre_proceso`, ON UPDATE CASCADE propaga el nuevo
   * nombre a listas, tarjetas y gráficas de forma atómica.
   */
  async update(db, oldName, p) {
    const { rows } = await db.query(
      `UPDATE procesos
          SET nombre_proceso = COALESCE($1::varchar, nombre_proceso),
              fecha_inicio = COALESCE($2::timestamptz, fecha_inicio),
              fecha_fin = COALESCE($3::timestamptz, fecha_fin),
              estado = COALESCE($4::varchar, estado),
              updated_at = NOW()
        WHERE nombre_proceso = $5
        RETURNING *`,
      [p.nombre ?? null, p.fechaInicio ?? null, p.fechaFin ?? null, p.estado ?? null, oldName],
    );
    return rows[0] || null;
  },

  /** ON DELETE CASCADE elimina listas, tarjetas y gráficas asociadas. */
  async remove(db, nombre) {
    const { rowCount } = await db.query('DELETE FROM procesos WHERE nombre_proceso = $1', [nombre]);
    return rowCount > 0;
  },
};

module.exports = procesos;
