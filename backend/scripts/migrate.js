'use strict';

// Uso: npm run migrate   (aplica las migraciones pendientes y termina)
require('dotenv').config();

const path = require('node:path');
const { loadConfig } = require('../src/config');
const { createLogger } = require('../src/logger');
const { createPool, ensureDatabaseExists, waitForDatabase } = require('../src/db/pool');
const { runMigrations } = require('../src/db/migrate');

(async () => {
  const config = loadConfig();
  const logger = createLogger({ level: config.logging.level, pretty: config.logging.pretty });
  if (config.db.autoCreate) await ensureDatabaseExists(config, logger);
  const pool = createPool(config, logger);
  try {
    await waitForDatabase(pool, logger);
    await runMigrations(pool, path.join(__dirname, '..', 'migrations'), logger);
  } finally {
    await pool.end();
  }
})().catch((err) => {
  console.error(err.message);
  process.exit(1);
});
