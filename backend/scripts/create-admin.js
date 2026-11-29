'use strict';

/**
 * Crea el primer usuario Supervisor (si aún no existe ninguno).
 * Uso:  ADMIN_EMAIL=jefe@empresa.com ADMIN_PASSWORD='una-clave-larga' npm run admin:create
 * (Las credenciales van por variables de entorno para que no queden en el historial del shell ni en `ps`.)
 */
require('dotenv').config();

const { loadConfig } = require('../src/config');
const { createLogger } = require('../src/logger');
const { createPool } = require('../src/db/pool');
const { ensureAdmin } = require('../src/db/bootstrap');
const { createPasswordService } = require('../src/services/passwords');

(async () => {
  const config = loadConfig();
  if (!config.bootstrap.adminEmail) {
    throw new Error('Define ADMIN_EMAIL y ADMIN_PASSWORD en el entorno.');
  }
  const logger = createLogger({ level: 'info', pretty: true });
  const pool = createPool(config, logger);
  try {
    const before = await pool.query(
      "SELECT COUNT(*)::int AS n FROM usuarios WHERE rol = 'Supervisor'",
    );
    if (before.rows[0].n > 0) {
      logger.info('Ya existe un Supervisor; no se crea otro.');
      return;
    }
    const passwords = createPasswordService({ rounds: config.auth.bcryptRounds });
    await ensureAdmin({ pool, passwords, config, logger });
  } finally {
    await pool.end();
  }
})().catch((err) => {
  console.error(err.message);
  process.exit(1);
});
