'use strict';

/** Acceso a datos de `usuarios`. `db` es un Pool o un Client de pg. */

// Nunca seleccionar `contrasena` salvo donde se necesita (login).
const PUBLIC_COLUMNS = 'id, nombre, apellido, correo, rol, ciudad, area, created_at, updated_at';

const usuarios = {
  async findByEmail(db, correo) {
    const { rows } = await db.query('SELECT * FROM usuarios WHERE LOWER(correo) = LOWER($1)', [
      correo,
    ]);
    return rows[0] || null;
  },

  async findById(db, id) {
    const { rows } = await db.query(
      `SELECT ${PUBLIC_COLUMNS}, password_changed_at FROM usuarios WHERE id = $1`,
      [id],
    );
    return rows[0] || null;
  },

  /** @param {{roles?: string[]}} [filter] */
  async list(db, { roles } = {}) {
    if (roles && roles.length > 0) {
      const { rows } = await db.query(
        `SELECT ${PUBLIC_COLUMNS} FROM usuarios WHERE rol = ANY($1::text[]) ORDER BY created_at ASC`,
        [roles],
      );
      return rows;
    }
    const { rows } = await db.query(
      `SELECT ${PUBLIC_COLUMNS} FROM usuarios ORDER BY created_at ASC`,
    );
    return rows;
  },

  async count(db) {
    const { rows } = await db.query('SELECT COUNT(*)::int AS count FROM usuarios');
    return rows[0].count;
  },

  /** Bloquea las filas de Supervisor y devuelve sus ids (para proteger al último). */
  async lockSupervisors(db) {
    const { rows } = await db.query("SELECT id FROM usuarios WHERE rol = 'Supervisor' FOR UPDATE");
    return rows.map((r) => r.id);
  },

  async create(db, u) {
    const { rows } = await db.query(
      `INSERT INTO usuarios (id, nombre, apellido, correo, contrasena, rol, ciudad, area)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
       RETURNING ${PUBLIC_COLUMNS}`,
      [u.id, u.nombre, u.apellido, u.correo, u.contrasenaHash, u.rol, u.ciudad, u.area],
    );
    return rows[0];
  },

  /** Actualización parcial: los campos null/undefined no se modifican. */
  async update(db, id, p) {
    const { rows } = await db.query(
      `UPDATE usuarios
          SET nombre = COALESCE($1::varchar, nombre),
              apellido = COALESCE($2::varchar, apellido),
              correo = COALESCE($3::varchar, correo),
              rol = COALESCE($4::varchar, rol),
              ciudad = COALESCE($5::varchar, ciudad),
              area = COALESCE($6::varchar, area),
              contrasena = COALESCE($7::varchar, contrasena),
              password_changed_at = CASE WHEN $7::varchar IS NULL THEN password_changed_at ELSE NOW() END,
              updated_at = NOW()
        WHERE id = $8
        RETURNING ${PUBLIC_COLUMNS}`,
      [
        p.nombre ?? null,
        p.apellido ?? null,
        p.correo ?? null,
        p.rol ?? null,
        p.ciudad ?? null,
        p.area ?? null,
        p.contrasenaHash ?? null,
        id,
      ],
    );
    return rows[0] || null;
  },

  async remove(db, id) {
    const { rowCount } = await db.query('DELETE FROM usuarios WHERE id = $1', [id]);
    return rowCount > 0;
  },
};

module.exports = usuarios;
