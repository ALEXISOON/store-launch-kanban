'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { fakeReq, fakeRes, run } = require('../helpers/http');
const { createRateLimiter, LoginGuard } = require('../../src/middleware/rateLimit');
const { securityHeaders } = require('../../src/middleware/securityHeaders');
const { requestContext } = require('../../src/middleware/requestContext');
const {
  errorHandler,
  notFoundHandler,
  asyncHandler,
} = require('../../src/middleware/errorHandler');
const { createAuthenticate, authorize } = require('../../src/middleware/auth');
const { createLogger } = require('../../src/logger');
const { AppError, unauthorized } = require('../../src/errors');
const { PERMISSIONS } = require('../../src/policies');

const silent = createLogger({ level: 'silent' });

// ------------------------------------------------------------------ rate limit
test('rate limiter: bloquea al superar el máximo y se reinicia con la ventana', async () => {
  let t = 1000;
  const limiter = createRateLimiter({ windowMs: 1000, max: 2, now: () => t });
  const req = fakeReq();
  assert.equal((await run(limiter, req)).nextArg, undefined);
  assert.equal((await run(limiter, req)).nextArg, undefined);
  const third = await run(limiter, req);
  assert.equal(third.nextArg.status, 429);
  assert.ok(third.nextArg.headers['Retry-After']);
  assert.equal(third.res.headers['ratelimit-remaining'], '0');
  // otra IP no se ve afectada
  assert.equal((await run(limiter, fakeReq({ ip: '10.0.0.9' }))).nextArg, undefined);
  t += 1500; // nueva ventana
  assert.equal((await run(limiter, req)).nextArg, undefined);
  limiter.close();
});

test('rate limiter: respeta skip()', async () => {
  const limiter = createRateLimiter({ windowMs: 1000, max: 0, skip: (r) => r.path === '/health' });
  assert.equal((await run(limiter, fakeReq({ path: '/health' }))).nextArg, undefined);
  assert.equal((await run(limiter, fakeReq({ path: '/x' }))).nextArg.status, 429);
  limiter.close();
});

test('LoginGuard: cuenta solo fallos, bloquea y se limpia con un acierto', () => {
  let t = 0;
  const g = new LoginGuard({ windowMs: 60000, maxFailures: 3, maxIpFailures: 100, now: () => t });
  for (let i = 0; i < 3; i += 1) {
    g.assertAllowed('1.1.1.1', 'a@x.com');
    g.recordFailure('1.1.1.1', 'a@x.com');
  }
  assert.throws(
    () => g.assertAllowed('1.1.1.1', 'A@X.com'),
    (e) => e.status === 429 && Boolean(e.headers['Retry-After']),
  );
  g.assertAllowed('1.1.1.1', 'otro@x.com'); // otro correo desde la misma IP aún puede
  g.assertAllowed('2.2.2.2', 'a@x.com'); // misma cuenta desde otra IP aún puede
  g.recordSuccess('1.1.1.1', 'a@x.com');
  g.assertAllowed('1.1.1.1', 'a@x.com');
  t += 120000;
  g.close();
});

test('LoginGuard: bloqueo por IP ante muchos correos distintos', () => {
  const g = new LoginGuard({ windowMs: 60000, maxFailures: 5, maxIpFailures: 4 });
  for (let i = 0; i < 4; i += 1) g.recordFailure('9.9.9.9', `u${i}@x.com`);
  assert.throws(
    () => g.assertAllowed('9.9.9.9', 'nuevo@x.com'),
    (e) => e.status === 429,
  );
  g.close();
});

// ------------------------------------------------------------------ cabeceras
test('securityHeaders: cabeceras base y HSTS solo si se pide', async () => {
  const a = await run(securityHeaders(), fakeReq());
  assert.equal(a.res.headers['x-content-type-options'], 'nosniff');
  assert.equal(a.res.headers['x-frame-options'], 'DENY');
  assert.equal(a.res.headers['cache-control'], 'no-store');
  assert.equal(a.res.headers['strict-transport-security'], undefined);
  const b = await run(securityHeaders({ hsts: true }), fakeReq());
  assert.match(b.res.headers['strict-transport-security'], /max-age=/);
});

// ------------------------------------------------------------ request context
test('requestContext: genera id, acepta uno válido y rechaza inyecciones', async () => {
  const mw = requestContext({ logger: silent });
  const a = await run(mw, fakeReq());
  assert.match(a.res.headers['x-request-id'], /^[0-9a-f-]{36}$/);
  const ok = await run(mw, fakeReq({ headers: { 'X-Request-Id': 'trace-abc-12345' } }));
  assert.equal(ok.res.headers['x-request-id'], 'trace-abc-12345');
  const evil = await run(mw, fakeReq({ headers: { 'X-Request-Id': 'a\r\nSet-Cookie: x=1' } }));
  assert.match(evil.res.headers['x-request-id'], /^[0-9a-f-]{36}$/);
});

test('requestContext: no registra la query string', async () => {
  const lines = [];
  const logger = createLogger({ level: 'info', stream: { write: (s) => lines.push(s) } });
  const mw = requestContext({ logger });
  const req = fakeReq({ originalUrl: '/procesos?token=SECRETO', method: 'GET' });
  const { res } = await run(mw, req);
  res.statusCode = 200;
  res.listeners.finish();
  assert.equal(lines.length, 1);
  assert.ok(!lines[0].includes('SECRETO'));
  assert.equal(JSON.parse(lines[0]).path, '/procesos');
});

// -------------------------------------------------------------- errorHandler
test('errorHandler: formato estándar, sin filtrar detalles internos', async () => {
  const handler = errorHandler({ logger: silent });
  const res = fakeRes();
  handler(new Error('relation "usuarios" does not exist'), fakeReq(), res, () => {});
  assert.equal(res.statusCode, 500);
  assert.deepEqual(Object.keys(res.body).sort(), ['code', 'error']);
  assert.equal(res.body.error, 'Error interno del servidor');
});

test('errorHandler: incluye requestId, detalles y cabeceras (Retry-After)', async () => {
  const handler = errorHandler({ logger: silent });
  const res = fakeRes();
  const req = fakeReq();
  req.id = 'rid-1';
  handler(
    new AppError(429, 'calma', {
      code: 'RATE_LIMITED',
      details: { a: 1 },
      headers: { 'Retry-After': '5' },
    }),
    req,
    res,
    () => {},
  );
  assert.equal(res.statusCode, 429);
  assert.deepEqual(res.body, {
    error: 'calma',
    code: 'RATE_LIMITED',
    details: { a: 1 },
    requestId: 'rid-1',
  });
  assert.equal(res.headers['retry-after'], '5');
});

test('notFoundHandler y asyncHandler encauzan errores a next()', async () => {
  const nf = await run(notFoundHandler, fakeReq());
  assert.equal(nf.nextArg.status, 404);
  const boom = new Error('x');
  const wrapped = asyncHandler(async () => {
    throw boom;
  });
  assert.equal((await run(wrapped, fakeReq())).nextArg, boom);
});

// ---------------------------------------------------------------------- auth
const USER = {
  id: '11111111-1111-1111-1111-111111111111',
  rol: 'Cont',
  correo: 'c@x.com',
  nombre: 'C',
  apellido: 'X',
  password_changed_at: new Date('2026-01-01T00:00:10Z'),
};
const makeAuth = ({ payload, user = USER, verifyError } = {}) =>
  createAuthenticate({
    tokens: {
      verify: () => {
        if (verifyError) throw verifyError;
        return (
          payload || {
            sub: USER.id,
            iat: Math.floor(new Date('2026-01-01T00:01:00Z').getTime() / 1000),
          }
        );
      },
    },
    findUserById: async () => user,
  });

test('authenticate: sin cabecera o con esquema distinto -> 401', async () => {
  const auth = makeAuth();
  assert.equal((await run(auth, fakeReq())).nextArg.status, 401);
  assert.equal(
    (await run(auth, fakeReq({ headers: { Authorization: 'Basic abc' } }))).nextArg.status,
    401,
  );
  assert.equal(
    (await run(auth, fakeReq({ headers: { Authorization: 'Bearer' } }))).nextArg.status,
    401,
  );
});

test('authenticate: token válido carga el usuario desde la BD (rol actual)', async () => {
  const auth = makeAuth();
  const req = fakeReq({ headers: { Authorization: 'Bearer tok' } });
  const { nextArg } = await run(auth, req);
  assert.equal(nextArg, undefined);
  assert.deepEqual(req.user, {
    id: USER.id,
    rol: 'Cont',
    correo: 'c@x.com',
    nombre: 'C',
    apellido: 'X',
  });
});

test('authenticate: token inválido/expirado propaga el 401 del servicio de tokens', async () => {
  const auth = makeAuth({ verifyError: unauthorized('Token inválido', 'TOKEN_INVALID') });
  const { nextArg } = await run(auth, fakeReq({ headers: { Authorization: 'Bearer x' } }));
  assert.equal(nextArg.code, 'TOKEN_INVALID');
});

test('authenticate: usuario eliminado o token anterior al cambio de contraseña -> 401', async () => {
  const gone = makeAuth({ user: null });
  assert.equal(
    (await run(gone, fakeReq({ headers: { Authorization: 'Bearer t' } }))).nextArg.code,
    'SESSION_INVALID',
  );

  const stale = makeAuth({
    payload: { sub: USER.id, iat: Math.floor(new Date('2025-12-31T00:00:00Z').getTime() / 1000) },
  });
  const r = await run(stale, fakeReq({ headers: { Authorization: 'Bearer t' } }));
  assert.equal(r.nextArg.code, 'SESSION_INVALID');
});

test('authenticate: token emitido en el mismo segundo que el cambio de contraseña es válido', async () => {
  const changed = new Date('2026-01-01T00:00:10.900Z');
  const auth = makeAuth({
    user: { ...USER, password_changed_at: changed },
    payload: { sub: USER.id, iat: Math.floor(changed.getTime() / 1000) },
  });
  const r = await run(auth, fakeReq({ headers: { Authorization: 'Bearer t' } }));
  assert.equal(r.nextArg, undefined);
});

test('authorize: permite, deniega (403) y exige sesión (401)', async () => {
  const mw = authorize(PERMISSIONS.solicitudes.review);
  assert.equal((await run(mw, fakeReq({ user: { rol: 'Cont' } }))).nextArg, undefined);
  assert.equal((await run(mw, fakeReq({ user: { rol: 'A.R' } }))).nextArg.status, 403);
  assert.equal((await run(mw, fakeReq())).nextArg.status, 401);
});
