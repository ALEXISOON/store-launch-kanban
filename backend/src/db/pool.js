'use strict';

const { Pool, Client } = require('pg');

/**
 * Crea el pool de conexiones. `statement_timeout` evita que una consulta colgada
 * bloquee conexiones indefinidamente.
 */
function createPool(config, logger) {
  const { db } = config;
  const base = db.connectionString
    ? { connectionString: db.connectionString }
    : {
        host: db.host,
        port: db.port,
        user: db.user,
        password: db.password,
        database: db.database,
      };

  const pool = new Pool({
    ...base,
    ssl: db.ssl || undefined,
    max: db.poolMax,
    idleTimeoutMillis: db.idleTimeoutMs,
    connectionTimeoutMillis: db.connectionTimeoutMs,
    statement_timeout: db.statementTimeoutMs || undefined,
    application_name: 'store-launch-kanban-api',
  });

  // Un error en un cliente inactivo no debe tumbar el proceso.
  pool.on('error', (err) => logger.error('error en cliente inactivo del pool', { err }));
  return pool;
}

/**
 * En desarrollo: crea la base de datos si no existe (conectando a la BD 'postgres').
 * Nunca se usa en producción.
 */
async function ensureDatabaseExists(config, logger) {
  const { db } = config;
  if (db.connectionString) return;
  if (!/^[A-Za-z0-9_]+$/.test(db.database)) {
    throw new Error(
      `Nombre de base de datos inválido: "${db.database}" (solo letras, números y _)`,
    );
  }
  const admin = new Client({
    host: db.host,
    port: db.port,
    user: db.user,
    password: db.password,
    database: 'postgres',
    ssl: db.ssl || undefined,
    connectionTimeoutMillis: db.connectionTimeoutMs,
  });
  try {
    await admin.connect();
    const res = await admin.query('SELECT 1 FROM pg_database WHERE datname = $1', [db.database]);
    if (res.rowCount === 0) {
      logger.info(`Creando base de datos "${db.database}"...`);
      await admin.query(`CREATE DATABASE "${db.database}"`);
    }
  } catch (err) {
    logger.warn(`No se pudo verificar/crear la base de datos "${db.database}": ${err.message}`);
  } finally {
    await admin.end().catch(() => {});
  }
}

/** Espera a que la BD acepte conexiones (útil con docker compose, donde arranca en paralelo). */
async function waitForDatabase(pool, logger, { attempts = 15, delayMs = 2000 } = {}) {
  let lastError;
  for (let i = 1; i <= attempts; i += 1) {
    try {
      await pool.query('SELECT 1');
      return;
    } catch (err) {
      lastError = err;
      logger.warn(`Base de datos no disponible (intento ${i}/${attempts}): ${err.message}`);
      await new Promise((resolve) => setTimeout(resolve, delayMs));
    }
  }
  throw lastError;
}

/** Ejecuta `fn(client)` dentro de una transacción. */
async function withTransaction(pool, fn) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await fn(client);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    throw err;
  } finally {
    client.release();
  }
}

module.exports = { createPool, ensureDatabaseExists, waitForDatabase, withTransaction };
