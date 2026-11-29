'use strict';

const crypto = require('node:crypto');

/**
 * Carga y valida la configuración desde variables de entorno.
 * - En desarrollo/test aplica valores por defecto cómodos.
 * - En cualquier otro entorno (producción, staging...) falla al arrancar si hay
 *   configuración insegura (secreto JWT débil, credenciales por defecto, etc.).
 */

class ConfigError extends Error {
  constructor(problems) {
    super(`Configuración inválida:\n - ${problems.join('\n - ')}`);
    this.name = 'ConfigError';
    this.problems = problems;
  }
}

const WEAK_JWT_PATTERNS = [
  /^change/i,
  /^cambia/i,
  /secret_key/i,
  /kanban_launch_secret/i,
  /^(secret|password|jwt|token|clave)$/i,
];
const WEAK_DB_PASSWORDS = new Set([
  '',
  'postgres',
  'password',
  'admin',
  'root',
  '123456',
  '12345678',
]);
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

/**
 * @param {NodeJS.ProcessEnv} [env]
 */
function loadConfig(env = process.env) {
  const problems = [];
  const warnings = [];

  const nodeEnv = env.NODE_ENV || 'development';
  const isTest = nodeEnv === 'test';
  const isProduction = nodeEnv !== 'development' && !isTest;

  const readString = (name, def) => {
    const raw = env[name];
    return raw === undefined || raw === '' ? def : raw;
  };
  const readInt = (
    name,
    def,
    { min = Number.MIN_SAFE_INTEGER, max = Number.MAX_SAFE_INTEGER } = {},
  ) => {
    const raw = env[name];
    if (raw === undefined || raw === '') return def;
    const n = Number(raw);
    if (!Number.isInteger(n) || n < min || n > max) {
      problems.push(`${name} debe ser un entero entre ${min} y ${max} (recibido "${raw}")`);
      return def;
    }
    return n;
  };
  const readBool = (name, def) => {
    const raw = env[name];
    if (raw === undefined || raw === '') return def;
    const v = String(raw).trim().toLowerCase();
    if (['true', '1', 'yes', 'on'].includes(v)) return true;
    if (['false', '0', 'no', 'off'].includes(v)) return false;
    problems.push(`${name} debe ser true o false (recibido "${raw}")`);
    return def;
  };
  const readList = (name) =>
    (env[name] || '')
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean);

  // ---------------------------------------------------------------- servidor
  const port = readInt('PORT', 3000, { min: 1, max: 65535 });
  const host = readString('HOST', '0.0.0.0');
  let trustProxy = false;
  if (env.TRUST_PROXY !== undefined && env.TRUST_PROXY !== '') {
    const raw = env.TRUST_PROXY.trim();
    if (raw === 'true') trustProxy = true;
    else if (raw === 'false') trustProxy = false;
    else if (/^\d+$/.test(raw)) trustProxy = Number(raw);
    else trustProxy = raw; // p. ej. "loopback" o una lista de CIDR
  }

  // ------------------------------------------------------------ base de datos
  const connectionString = readString('DATABASE_URL', undefined);
  const db = {
    connectionString,
    host: readString('DB_HOST', isProduction ? undefined : 'localhost'),
    port: readInt('DB_PORT', 5432, { min: 1, max: 65535 }),
    user: readString('DB_USER', isProduction ? undefined : 'postgres'),
    password: readString('DB_PASSWORD', isProduction ? undefined : 'postgres'),
    database: readString('DB_NAME', 'kanban_launch'),
    ssl: false,
    poolMax: readInt('DB_POOL_MAX', 10, { min: 1, max: 100 }),
    statementTimeoutMs: readInt('DB_STATEMENT_TIMEOUT_MS', 15000, { min: 0, max: 600000 }),
    connectionTimeoutMs: readInt('DB_CONNECTION_TIMEOUT_MS', 5000, { min: 100, max: 120000 }),
    idleTimeoutMs: readInt('DB_IDLE_TIMEOUT_MS', 30000, { min: 1000, max: 3600000 }),
    autoCreate: readBool('DB_AUTO_CREATE', !isProduction),
  };
  if (readBool('DB_SSL', false)) {
    db.ssl = { rejectUnauthorized: readBool('DB_SSL_REJECT_UNAUTHORIZED', true) };
  }
  if (!connectionString && isProduction) {
    for (const [key, envName] of [
      ['host', 'DB_HOST'],
      ['user', 'DB_USER'],
      ['password', 'DB_PASSWORD'],
    ]) {
      if (!db[key])
        problems.push(`${envName} es obligatorio en producción (o define DATABASE_URL)`);
    }
    if (db.password !== undefined && WEAK_DB_PASSWORDS.has(db.password)) {
      problems.push('DB_PASSWORD es débil o la de por defecto; define una contraseña robusta');
    }
  }

  // ------------------------------------------------------------ autenticación
  let jwtSecret = readString('JWT_SECRET', undefined);
  if (!jwtSecret) {
    if (isProduction) {
      problems.push('JWT_SECRET es obligatorio en producción (mínimo 32 caracteres aleatorios)');
    } else {
      jwtSecret = crypto.randomBytes(48).toString('hex');
      if (!isTest) {
        warnings.push(
          'JWT_SECRET no está definido: se generó uno temporal. Las sesiones se cerrarán al reiniciar el servidor.',
        );
      }
    }
  } else {
    const weak = WEAK_JWT_PATTERNS.some((re) => re.test(jwtSecret));
    if (jwtSecret.length < 32 || weak) {
      const msg =
        'JWT_SECRET es débil (mínimo 32 caracteres y no puede ser un valor de ejemplo). ' +
        "Genera uno con: node -e \"console.log(require('crypto').randomBytes(48).toString('hex'))\"";
      if (isProduction) problems.push(msg);
      else warnings.push(msg);
    }
  }
  const auth = {
    jwtSecret,
    jwtExpiresIn: readString('JWT_EXPIRES_IN', '8h'),
    jwtIssuer: readString('JWT_ISSUER', 'store-launch-kanban'),
    bcryptRounds: readInt('BCRYPT_ROUNDS', isProduction ? 12 : 10, { min: 10, max: 15 }),
  };

  // --------------------------------------------------------------------- CORS
  let corsOrigins = readList('CORS_ORIGINS');
  for (const origin of corsOrigins) {
    if (origin !== '*' && !/^https?:\/\/[^/\s]+$/.test(origin)) {
      problems.push(
        `CORS_ORIGINS contiene un origen inválido: "${origin}" (formato esperado: https://dominio.com, sin ruta ni "/" final)`,
      );
    }
  }
  if (corsOrigins.length === 0 && !isProduction) corsOrigins = ['*'];
  if (isProduction && corsOrigins.includes('*')) {
    problems.push('CORS_ORIGINS no puede ser "*" en producción; lista los orígenes permitidos');
  }
  if (isProduction && corsOrigins.length === 0) {
    warnings.push(
      'CORS_ORIGINS vacío: solo se aceptarán clientes que no sean navegadores (apps móviles/escritorio). ' +
        'Si publicas Flutter Web en otro dominio, defínelo en CORS_ORIGINS.',
    );
  }

  // ------------------------------------------------------------- rate limiting
  const rateLimit = {
    globalMax: readInt('RATE_LIMIT_MAX', 1000, { min: 10, max: 1000000 }),
    globalWindowMs: readInt('RATE_LIMIT_WINDOW_MS', 60000, { min: 1000, max: 3600000 }),
    loginMaxFailures: readInt('LOGIN_MAX_FAILURES', 10, { min: 3, max: 1000 }),
    loginIpMaxFailures: readInt('LOGIN_IP_MAX_FAILURES', 100, { min: 10, max: 100000 }),
    loginWindowMs: readInt('LOGIN_WINDOW_MS', 15 * 60 * 1000, { min: 1000, max: 24 * 3600000 }),
  };

  // ------------------------------------------------------------------ archivos
  const uploads = {
    maxBytes: readInt('UPLOAD_MAX_MB', 10, { min: 1, max: 50 }) * 1024 * 1024,
  };

  // ------------------------------------------------------------------- logging
  const level = readString('LOG_LEVEL', isTest ? 'silent' : 'info');
  if (!['debug', 'info', 'warn', 'error', 'silent'].includes(level)) {
    problems.push(`LOG_LEVEL inválido: "${level}" (debug|info|warn|error|silent)`);
  }
  const logging = { level, pretty: !isProduction && readBool('LOG_PRETTY', true) };

  // ----------------------------------------------------------------- arranque
  const adminEmail = readString('ADMIN_EMAIL', undefined);
  const adminPassword = readString('ADMIN_PASSWORD', undefined);
  if (Boolean(adminEmail) !== Boolean(adminPassword)) {
    problems.push('ADMIN_EMAIL y ADMIN_PASSWORD deben definirse juntos');
  }
  if (adminEmail && !EMAIL_RE.test(adminEmail)) problems.push('ADMIN_EMAIL no es un correo válido');
  const bootstrap = {
    autoMigrate: readBool('AUTO_MIGRATE', true),
    seedDemo: readBool('SEED_DEMO_DATA', false),
    adminEmail,
    adminPassword,
    adminName: readString('ADMIN_NAME', 'Administrador'),
    adminLastName: readString('ADMIN_LASTNAME', 'Sistema'),
  };
  if (isProduction && bootstrap.seedDemo) {
    problems.push(
      'SEED_DEMO_DATA no puede ser true en producción (crearía usuarios con contraseña conocida)',
    );
  }

  if (problems.length > 0) throw new ConfigError(problems);

  return Object.freeze({
    env: nodeEnv,
    isProduction,
    isTest,
    server: { port, host, trustProxy, shutdownTimeoutMs: 10000 },
    db,
    auth,
    cors: { origins: corsOrigins },
    rateLimit,
    uploads,
    logging,
    bootstrap,
    warnings,
  });
}

module.exports = { loadConfig, ConfigError };
