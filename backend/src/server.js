'use strict';

require('dotenv').config();

const path = require('node:path');

const { loadConfig, ConfigError } = require('./config');
const { createLogger } = require('./logger');
const { createPool, ensureDatabaseExists, waitForDatabase } = require('./db/pool');
const { runMigrations } = require('./db/migrate');
const { ensureAdmin, seedDemoData } = require('./db/bootstrap');
const { createPasswordService } = require('./services/passwords');
const { createApp } = require('./app');

const MIGRATIONS_DIR = path.join(__dirname, '..', 'migrations');

async function main() {
  let config;
  try {
    config = loadConfig();
  } catch (err) {
    if (err instanceof ConfigError) {
      // El logger aún no existe: salida directa y código de error.
      console.error(`\n${err.message}\n`);
      process.exit(1);
    }
    throw err;
  }

  const logger = createLogger({ level: config.logging.level, pretty: config.logging.pretty });
  config.warnings.forEach((w) => logger.warn(w));

  if (config.db.autoCreate) await ensureDatabaseExists(config, logger);

  const pool = createPool(config, logger);
  await waitForDatabase(pool, logger);
  logger.info('Conectado a PostgreSQL');

  if (config.bootstrap.autoMigrate) {
    await runMigrations(pool, MIGRATIONS_DIR, logger);
  }

  const passwords = createPasswordService({ rounds: config.auth.bcryptRounds });
  await ensureAdmin({ pool, passwords, config, logger });
  if (config.bootstrap.seedDemo) await seedDemoData({ pool, passwords, logger });

  const app = createApp({ config, logger, pool });
  const server = app.listen(config.server.port, config.server.host, () => {
    logger.info(
      `API Store Launch Kanban escuchando en http://${config.server.host}:${config.server.port}`,
      {
        env: config.env,
      },
    );
  });
  // Timeouts por encima de los de un balanceador típico (evita 502 intermitentes).
  server.keepAliveTimeout = 65000;
  server.headersTimeout = 66000;
  server.requestTimeout = 60000;

  let shuttingDown = false;
  async function shutdown(signal, exitCode = 0) {
    if (shuttingDown) return;
    shuttingDown = true;
    logger.info(`Recibido ${signal}: cerrando...`);
    const force = setTimeout(() => {
      logger.error('Cierre forzado por timeout');
      process.exit(1);
    }, config.server.shutdownTimeoutMs);
    force.unref();
    server.close(async () => {
      app.locals.close();
      await pool.end().catch(() => {});
      logger.info('Servidor detenido');
      process.exit(exitCode);
    });
  }
  process.on('SIGTERM', () => shutdown('SIGTERM'));
  process.on('SIGINT', () => shutdown('SIGINT'));
  process.on('unhandledRejection', (reason) => {
    logger.error('unhandledRejection', { err: reason });
    shutdown('unhandledRejection', 1);
  });
  process.on('uncaughtException', (err) => {
    logger.error('uncaughtException', { err });
    shutdown('uncaughtException', 1);
  });
}

main().catch((err) => {
  console.error('Error crítico al iniciar:', err.message);
  process.exit(1);
});
