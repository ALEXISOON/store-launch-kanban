'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { createLogger, sanitize } = require('../../src/logger');

function capture(opts = {}) {
  const lines = [];
  const logger = createLogger({
    stream: { write: (s) => lines.push(s) },
    now: () => new Date('2026-01-01T00:00:00Z'),
    ...opts,
  });
  return { logger, lines };
}

test('emite JSON por línea con nivel y mensaje', () => {
  const { logger, lines } = capture();
  logger.info('hola', { a: 1 });
  const rec = JSON.parse(lines[0]);
  assert.deepEqual(rec, { time: '2026-01-01T00:00:00.000Z', level: 'info', msg: 'hola', a: 1 });
});

test('respeta el nivel mínimo', () => {
  const { logger, lines } = capture({ level: 'warn' });
  logger.info('no');
  logger.warn('sí');
  assert.equal(lines.length, 1);
});

test('redacta campos sensibles en cualquier nivel de anidación', () => {
  const { logger, lines } = capture();
  logger.info('x', {
    contraseña: 'secreta',
    password: 'p',
    headers: { Authorization: 'Bearer abc', ok: 1 },
    lista: [{ token: 't' }],
  });
  const rec = JSON.parse(lines[0]);
  assert.equal(rec.contraseña, '[REDACTED]');
  assert.equal(rec.password, '[REDACTED]');
  assert.equal(rec.headers.Authorization, '[REDACTED]');
  assert.equal(rec.headers.ok, 1);
  assert.equal(rec.lista[0].token, '[REDACTED]');
  assert.ok(!lines[0].includes('secreta'));
});

test('serializa errores y buffers, y no se rompe con ciclos profundos', () => {
  const { logger, lines } = capture();
  const deep = { a: { b: { c: { d: { e: { f: { g: 1 } } } } } } };
  logger.error('fallo', { err: new Error('boom'), file: Buffer.alloc(5), deep });
  const rec = JSON.parse(lines[0]);
  assert.equal(rec.err.message, 'boom');
  assert.equal(rec.file, '[Buffer 5 bytes]');
  assert.equal(sanitize(deep).a.b.c.d.e, '[Object]');
});

test('child agrega bindings; formato pretty es legible', () => {
  const { logger, lines } = capture({ pretty: true });
  logger.child({ requestId: 'r1' }).info('ok');
  assert.match(lines[0], /^2026-01-01T00:00:00\.000Z INFO\s+ok \{"requestId":"r1"\}\n$/);
});
