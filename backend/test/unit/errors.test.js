'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { AppError, toAppError, badRequest, tooManyRequests } = require('../../src/errors');

test('AppError conserva status, código y detalles', () => {
  const e = badRequest('mal', { campo: 'x' });
  assert.equal(e.status, 400);
  assert.equal(e.code, 'BAD_REQUEST');
  assert.deepEqual(e.details, { campo: 'x' });
});

test('tooManyRequests añade Retry-After', () => {
  assert.equal(tooManyRequests('x', 30).headers['Retry-After'], '30');
});

test('traduce errores de PostgreSQL por SQLSTATE', () => {
  assert.equal(toAppError(Object.assign(new Error('dup'), { code: '23505' })).status, 409);
  assert.equal(toAppError(Object.assign(new Error('fk'), { code: '23503' })).status, 409);
  assert.equal(toAppError(Object.assign(new Error('uuid'), { code: '22P02' })).status, 400);
  assert.equal(toAppError(Object.assign(new Error('len'), { code: '22001' })).status, 400);
  assert.equal(toAppError(Object.assign(new Error('timeout'), { code: '57014' })).status, 503);
  assert.equal(toAppError(Object.assign(new Error('x'), { code: '08006' })).status, 503);
  assert.equal(toAppError(Object.assign(new Error('x'), { code: 'ECONNREFUSED' })).status, 503);
});

test('no filtra detalles internos en errores desconocidos', () => {
  const e = toAppError(new Error('SELECT * FROM usuarios WHERE password = ...'));
  assert.equal(e.status, 500);
  assert.equal(e.message, 'Error interno del servidor');
  assert.ok(e.cause instanceof Error); // solo para el log
});

test('errores de body-parser y multer', () => {
  assert.equal(toAppError({ type: 'entity.parse.failed' }).status, 400);
  assert.equal(toAppError({ type: 'entity.too.large' }).status, 413);
  assert.equal(toAppError({ name: 'MulterError', code: 'LIMIT_FILE_SIZE' }).status, 413);
  assert.equal(toAppError({ name: 'MulterError', code: 'LIMIT_UNEXPECTED_FILE' }).status, 400);
});

test('un AppError pasa sin cambios y un valor no-Error se envuelve', () => {
  const e = new AppError(418, 'té');
  assert.equal(toAppError(e), e);
  assert.equal(toAppError('texto').status, 500);
});
