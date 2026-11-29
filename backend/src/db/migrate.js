'use strict';

const fs = require('node:fs');
const path = require('node:path');

const LOCK_ID = 727274; // clave arbitraria del advisory lock (evita migraciones concurrentes)
const FILE_RE = /^(\d{3,})_([a-z0-9_]+)\.sql$/;

/**
 * Lista las migraciones de un directorio, ordenadas por versión.
 * @returns {{version: string, name: string, file: string}[]}
 */
function listMigrations(dir) {
  return fs
    .readdirSync(dir)
    .map((file) => {
      const m = FILE_RE.exec(file);
      return m ? { version: m[1], name: m[2], file: path.join(dir, file) } : null;
    })
    .filter(Boolean)
    .sort((a, b) => a.version.localeCompare(b.version));
}

/**
 * Aplica las migraciones pendientes, cada una en su propia transacción.
 * Segura con varias réplicas arrancando a la vez (advisory lock).
 */
async function runMigrations(pool, dir, logger) {
  const migrations = listMigrations(dir);
  const client = await pool.connect();
  try {
    await client.query('SELECT pg_advisory_lock($1)', [LOCK_ID]);
    await client.query(`
      CREATE TABLE IF NOT EXISTS schema_migrations (
        version TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      )`);
    const { rows } = await client.query('SELECT version FROM schema_migrations');
    const applied = new Set(rows.map((r) => r.version));

    let count = 0;
    for (const m of migrations) {
      if (applied.has(m.version)) continue;
      const sql = fs.readFileSync(m.file, 'utf8');
      logger.info(`Aplicando migración ${m.version}_${m.name}...`);
      try {
        await client.query('BEGIN');
        await client.query('SET LOCAL statement_timeout = 0');
        await client.query(sql);
        await client.query('INSERT INTO schema_migrations (version, name) VALUES ($1, $2)', [
          m.version,
          m.name,
        ]);
        await client.query('COMMIT');
        count += 1;
      } catch (err) {
        await client.query('ROLLBACK').catch(() => {});
        throw new Error(`Falló la migración ${m.version}_${m.name}: ${err.message}`);
      }
    }
    logger.info(
      count > 0
        ? `Migraciones aplicadas: ${count}`
        : 'Base de datos al día (sin migraciones pendientes)',
    );
  } finally {
    await client.query('SELECT pg_advisory_unlock($1)', [LOCK_ID]).catch(() => {});
    client.release();
  }
}

module.exports = { runMigrations, listMigrations, FILE_RE };
