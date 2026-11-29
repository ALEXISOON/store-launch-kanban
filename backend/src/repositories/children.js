'use strict';

/**
 * Repositorios de las entidades hijas de un proceso: listas, tarjetas y gráficas.
 * Todas las consultas por id exigen también el nombre del proceso, de modo que
 * /procesos/A/cards/<id de una tarjeta de B> responde 404 en lugar de operar sobre B.
 */

/**
 * Construye un UPDATE parcial a partir de una lista blanca de columnas (los nombres de columna
 * jamás provienen del cliente).
 */
function buildUpdate(table, columnMap, patch, id, processName) {
  const entries = Object.entries(patch).filter(([key]) => Object.hasOwn(columnMap, key));
  const sets = entries.map(([key], i) => `${columnMap[key]} = $${i + 1}`);
  sets.push('updated_at = NOW()');
  const values = entries.map(([, value]) => value);
  const text =
    `UPDATE ${table} SET ${sets.join(', ')} ` +
    `WHERE id = $${values.length + 1} AND nombre_proceso = $${values.length + 2} RETURNING *`;
  return { text, values: [...values, id, processName] };
}

const LISTA_COLUMNS = { titulo: 'titulo', orden: 'orden' };
const TARJETA_COLUMNS = {
  idLista: 'id_lista',
  titulo: 'titulo',
  descripcion: 'descripcion',
  miembro: 'miembro',
  tarea: 'tarea',
  tiempo: 'tiempo',
  fechaInicio: 'fecha_inicio',
  fechaVencimiento: 'fecha_vencimiento',
  estado: 'estado',
  fechaCompletado: 'fecha_completado',
  tiendaAsignada: 'tienda_asignada',
  descripcionTienda: 'descripcion_tienda',
};
const GRAFICA_COLUMNS = { tipoGrafica: 'tipo_grafica', filtro: 'filtro', periodo: 'periodo' };

const listas = {
  async listByProceso(db, proceso) {
    const { rows } = await db.query(
      'SELECT * FROM listas WHERE nombre_proceso = $1 ORDER BY created_at ASC',
      [proceso],
    );
    return rows;
  },

  async findInProceso(db, proceso, id) {
    const { rows } = await db.query('SELECT * FROM listas WHERE id = $1 AND nombre_proceso = $2', [
      id,
      proceso,
    ]);
    return rows[0] || null;
  },

  async create(db, l) {
    const { rows } = await db.query(
      `INSERT INTO listas (id, nombre_proceso, titulo, orden)
       VALUES ($1, $2, $3, $4) RETURNING *`,
      [l.id, l.proceso, l.titulo, l.orden ?? 0],
    );
    return rows[0];
  },

  async update(db, proceso, id, patch) {
    const q = buildUpdate('listas', LISTA_COLUMNS, patch, id, proceso);
    const { rows } = await db.query(q.text, q.values);
    return rows[0] || null;
  },

  /** ON DELETE CASCADE elimina las tarjetas de la lista. */
  async remove(db, proceso, id) {
    const { rowCount } = await db.query(
      'DELETE FROM listas WHERE id = $1 AND nombre_proceso = $2',
      [id, proceso],
    );
    return rowCount > 0;
  },
};

const tarjetas = {
  async listByProceso(db, proceso) {
    const { rows } = await db.query(
      'SELECT * FROM tarjetas WHERE nombre_proceso = $1 ORDER BY created_at ASC',
      [proceso],
    );
    return rows;
  },

  async findInProceso(db, proceso, id) {
    const { rows } = await db.query(
      'SELECT * FROM tarjetas WHERE id = $1 AND nombre_proceso = $2',
      [id, proceso],
    );
    return rows[0] || null;
  },

  async create(db, t) {
    const { rows } = await db.query(
      `INSERT INTO tarjetas (
         id, nombre_proceso, id_lista, titulo, descripcion, miembro, tarea, tiempo,
         fecha_inicio, fecha_vencimiento, estado, fecha_completado, tienda_asignada, descripcion_tienda
       ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14)
       RETURNING *`,
      [
        t.id,
        t.proceso,
        t.idLista,
        t.titulo,
        t.descripcion ?? '',
        t.miembro ?? '',
        t.tarea ?? '',
        t.tiempo ?? '',
        t.fechaInicio ?? null,
        t.fechaVencimiento ?? null,
        t.estado ?? 'pendiente',
        t.fechaCompletado ?? null,
        t.tiendaAsignada ?? '',
        t.descripcionTienda ?? '',
      ],
    );
    return rows[0];
  },

  async update(db, proceso, id, patch) {
    const q = buildUpdate('tarjetas', TARJETA_COLUMNS, patch, id, proceso);
    const { rows } = await db.query(q.text, q.values);
    return rows[0] || null;
  },

  async remove(db, proceso, id) {
    const { rowCount } = await db.query(
      'DELETE FROM tarjetas WHERE id = $1 AND nombre_proceso = $2',
      [id, proceso],
    );
    return rowCount > 0;
  },
};

const graficas = {
  async listByProceso(db, proceso) {
    const { rows } = await db.query(
      'SELECT * FROM graficas WHERE nombre_proceso = $1 ORDER BY created_at ASC',
      [proceso],
    );
    return rows;
  },

  async findInProceso(db, proceso, id) {
    const { rows } = await db.query(
      'SELECT * FROM graficas WHERE id = $1 AND nombre_proceso = $2',
      [id, proceso],
    );
    return rows[0] || null;
  },

  async create(db, g) {
    const { rows } = await db.query(
      `INSERT INTO graficas (id, nombre_proceso, tipo_grafica, filtro, periodo)
       VALUES ($1, $2, $3, $4, $5) RETURNING *`,
      [g.id, g.proceso, g.tipoGrafica, g.filtro, g.periodo],
    );
    return rows[0];
  },

  async update(db, proceso, id, patch) {
    const q = buildUpdate('graficas', GRAFICA_COLUMNS, patch, id, proceso);
    const { rows } = await db.query(q.text, q.values);
    return rows[0] || null;
  },

  async remove(db, proceso, id) {
    const { rowCount } = await db.query(
      'DELETE FROM graficas WHERE id = $1 AND nombre_proceso = $2',
      [id, proceso],
    );
    return rowCount > 0;
  },
};

module.exports = { listas, tarjetas, graficas, buildUpdate };
