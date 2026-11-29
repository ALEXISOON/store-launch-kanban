'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { loadConfig, ConfigError } = require('../../src/config');

const STRONG = 'a'.repeat(16) + 'B'.repeat(16) + '1234';
const prodEnv = (extra = {}) => ({
  NODE_ENV: 'production',
  DB_HOST: 'db',
  DB_USER: 'kanban',
  DB_PASSWORD: 'una-clave-robusta-123',
  JWT_SECRET: STRONG,
  CORS_ORIGINS: 'https://app.example.com',
  ...extra,
});

test('desarrollo: valores por defecto y secreto JWT temporal', () => {
  const c = loadConfig({});
  assert.equal(c.isProduction, false);
  assert.equal(c.server.port, 3000);
  assert.equal(c.db.host, 'localhost');
  assert.ok(c.auth.jwtSecret.length >= 64);
  assert.deepEqual(c.cors.origins, ['*']);
  assert.ok(c.warnings.some((w) => w.includes('JWT_SECRET')));
});

test('producción válida', () => {
  const c = loadConfig(prodEnv());
  assert.equal(c.isProduction, true);
  assert.equal(c.auth.bcryptRounds, 12);
  assert.equal(c.db.autoCreate, false);
  assert.deepEqual(c.cors.origins, ['https://app.example.com']);
});

test('producción rechaza JWT_SECRET ausente, corto o de ejemplo', () => {
  for (const secret of [
    undefined,
    'corto',
    'kanban_launch_secret_key_2026_segura',
    'change-me-' + 'x'.repeat(40),
  ]) {
    const env = prodEnv();
    if (secret === undefined) delete env.JWT_SECRET;
    else env.JWT_SECRET = secret;
    assert.throws(() => loadConfig(env), ConfigError, String(secret));
  }
});

test('producción rechaza contraseña de BD por defecto, SEED_DEMO_DATA y CORS "*"', () => {
  assert.throws(() => loadConfig(prodEnv({ DB_PASSWORD: 'postgres' })), ConfigError);
  assert.throws(() => loadConfig(prodEnv({ SEED_DEMO_DATA: 'true' })), ConfigError);
  assert.throws(() => loadConfig(prodEnv({ CORS_ORIGINS: '*' })), ConfigError);
});

test('producción exige host/usuario/contraseña de BD si no hay DATABASE_URL', () => {
  const env = prodEnv();
  delete env.DB_HOST;
  assert.throws(() => loadConfig(env), /DB_HOST/);
  assert.doesNotThrow(() => loadConfig({ ...env, DATABASE_URL: 'postgresql://u:p@h/db' }));
});

test('un entorno distinto de development/test se trata como producción', () => {
  assert.throws(() => loadConfig({ NODE_ENV: 'staging' }), ConfigError);
});

test('valida enteros, booleanos y orígenes CORS', () => {
  assert.throws(() => loadConfig({ PORT: 'abc' }), /PORT/);
  assert.throws(() => loadConfig({ PORT: '70000' }), /PORT/);
  assert.throws(() => loadConfig({ DB_SSL: 'quizás' }), /DB_SSL/);
  assert.throws(() => loadConfig({ CORS_ORIGINS: 'https://x.com/ruta' }), /CORS_ORIGINS/);
  assert.throws(() => loadConfig({ LOG_LEVEL: 'ruidoso' }), /LOG_LEVEL/);
});

test('ADMIN_EMAIL y ADMIN_PASSWORD deben ir juntos', () => {
  assert.throws(() => loadConfig({ ADMIN_EMAIL: 'a@b.co' }), /juntos/);
  assert.doesNotThrow(() => loadConfig({ ADMIN_EMAIL: 'a@b.co', ADMIN_PASSWORD: 'x' }));
});

test('TRUST_PROXY se interpreta como booleano, número o texto', () => {
  assert.equal(loadConfig({ TRUST_PROXY: 'true' }).server.trustProxy, true);
  assert.equal(loadConfig({ TRUST_PROXY: '2' }).server.trustProxy, 2);
  assert.equal(loadConfig({ TRUST_PROXY: 'loopback' }).server.trustProxy, 'loopback');
  assert.equal(loadConfig({}).server.trustProxy, false);
});

test('la configuración es inmutable', () => {
  const c = loadConfig({});
  assert.throws(() => {
    c.env = 'production';
  }, TypeError);
});
