'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const s = require('../../src/validation/schemas');
const { passwordProblem } = require('../../src/validation/password');

const expectBad = (fn, re) =>
  assert.throws(fn, (e) => e.status === 400 && (!re || re.test(e.message)));

test('parseRegistro: caso válido normaliza el correo', () => {
  const r = s.parseRegistro({
    nombre: ' Ana ',
    apellido: 'Gil',
    correo: 'Ana@Kanban.test ',
    contraseña: 'Clave-segura-9',
    rol: 'SD_USER',
    ciudad: 'Quito',
    area: 'TI',
  });
  assert.equal(r.nombre, 'Ana');
  assert.equal(r.correo, 'ana@kanban.test');
  assert.equal(r.contrasena, 'Clave-segura-9');
});

test('parseRegistro: rechaza rol/ciudad/área inválidos, correo malo y contraseña débil', () => {
  const base = {
    nombre: 'A',
    apellido: 'B',
    correo: 'a@b.co',
    contraseña: 'Clave-segura-9',
    rol: 'Op',
    ciudad: 'Quito',
    area: 'TI',
  };
  expectBad(() => s.parseRegistro({ ...base, rol: 'Root' }), /rol/i);
  expectBad(() => s.parseRegistro({ ...base, ciudad: 'Mordor' }), /ciudad/i);
  expectBad(() => s.parseRegistro({ ...base, area: 'X' }));
  expectBad(() => s.parseRegistro({ ...base, correo: 'no-es-correo' }), /correo/i);
  expectBad(() => s.parseRegistro({ ...base, contraseña: '123456' }), /8 caracteres/);
  expectBad(() => s.parseRegistro({ ...base, contraseña: undefined }), /obligatoria/);
  expectBad(() => s.parseRegistro({ ...base, nombre: 'x'.repeat(101) }), /100/);
  expectBad(() => s.parseRegistro(null));
  expectBad(() => s.parseRegistro([]));
});

test('parseRegistro: acumula todos los errores en details', () => {
  try {
    s.parseRegistro({});
    assert.fail('debía lanzar');
  } catch (e) {
    assert.equal(e.status, 400);
    for (const f of ['nombre', 'apellido', 'correo', 'rol', 'ciudad', 'area'])
      assert.ok(e.details[f], f);
  }
});

test('parseLogin: no recorta ni cambia la contraseña; normaliza el correo', () => {
  const r = s.parseLogin({ correo: ' Admin@Kanban.test', contraseña: ' con espacios ' });
  assert.equal(r.correo, 'admin@kanban.test');
  assert.equal(r.contrasena, ' con espacios ');
  expectBad(() => s.parseLogin({ correo: 'a@b.c' }));
  expectBad(() => s.parseLogin({ correo: 'a@b.c', contraseña: 123456 }));
});

test('parseUsuarioUpdate: contraseña vacía = sin cambio; parcial; valida lo enviado', () => {
  assert.deepEqual(s.parseUsuarioUpdate({ nombre: 'Z', contraseña: '' }), { nombre: 'Z' });
  assert.deepEqual(s.parseUsuarioUpdate({}), {});
  const r = s.parseUsuarioUpdate({ contraseña: 'Otra-clave-larga' });
  assert.equal(r.contrasena, 'Otra-clave-larga');
  expectBad(() => s.parseUsuarioUpdate({ contraseña: 'corta' }), /8 caracteres/);
  expectBad(() => s.parseUsuarioUpdate({ rol: 'Dios' }));
});

test('parseSolicitudCreate ignora el estado enviado (no hay auto-aprobación)', () => {
  const r = s.parseSolicitudCreate({
    nombreTienda: 'Tienda X',
    direccion: 'Av. 1',
    justificacion: 'Porque sí',
    estado: 'aprobada',
  });
  assert.equal(r.estado, undefined);
  expectBad(() => s.parseSolicitudCreate({ nombreTienda: 'a' }));
});

test('parseSolicitudEstado: solo estados permitidos', () => {
  assert.equal(s.parseSolicitudEstado({ estado: 'en revisión' }).estado, 'en revisión');
  expectBad(() => s.parseSolicitudEstado({ estado: 'hackeada' }));
  expectBad(() => s.parseSolicitudEstado({}));
});

test('procesos: fechas válidas y alias histórico echo -> hecho', () => {
  const r = s.parseProcesoCreate({
    nombre: ' Tienda 1 ',
    fechaInicio: '2026-01-01T00:00:00.000Z',
    fechaFin: '2026-02-01T00:00:00.000Z',
    estado: 'echo',
  });
  assert.equal(r.nombre, 'Tienda 1');
  assert.equal(r.estado, 'hecho');
  assert.ok(r.fechaInicio instanceof Date);
  expectBad(
    () => s.parseProcesoCreate({ nombre: 'x', fechaInicio: 'ayer', fechaFin: '2026-01-01' }),
    /fecha/i,
  );
  expectBad(() =>
    s.parseProcesoCreate({
      nombre: 'x',
      fechaInicio: '2026-01-01',
      fechaFin: '2026-02-01',
      estado: 'raro',
    }),
  );
  assert.deepEqual(s.parseProcesoUpdate({}), {});
});

test('tarjetas: parcial vs. completa, fechas nulas y estado', () => {
  const idLista = '11111111-1111-1111-1111-111111111111';
  const full = s.parseTarjeta({ titulo: 'T', idLista, fechaInicio: null, estado: 'en_progreso' });
  assert.equal(full.fechaInicio, null);
  assert.equal(full.estado, 'en_progreso');
  expectBad(() => s.parseTarjeta({ idLista }), /título/i);
  expectBad(() => s.parseTarjeta({ titulo: 'T', idLista: 'no-uuid' }));
  expectBad(() => s.parseTarjeta({ titulo: 'T', idLista, estado: 'terminado' }));
  assert.deepEqual(s.parseTarjeta({}, { partial: true }), {});
  // fechaCompletado explícitamente null se conserva (limpiar), ausente queda undefined
  assert.equal(s.parseTarjeta({ fechaCompletado: null }, { partial: true }).fechaCompletado, null);
  assert.equal('fechaCompletado' in s.parseTarjeta({ titulo: 'x' }, { partial: true }), false);
  // la app envía _id en el cuerpo: se ignora sin error
  assert.doesNotThrow(() => s.parseTarjeta({ _id: 'x', titulo: 'T', idLista }));
});

test('listas y gráficas: valores por defecto en alta, parciales en edición', () => {
  assert.deepEqual(s.parseLista({ titulo: ' L ' }), { titulo: 'L' });
  expectBad(() => s.parseLista({}));
  expectBad(() => s.parseLista({ titulo: 'L', orden: -1 }));
  assert.deepEqual(s.parseGrafica({}), {
    tipoGrafica: 'Barras',
    filtro: 'estado',
    periodo: 'Semana pasada',
  });
  assert.deepEqual(s.parseGrafica({ filtro: 'x' }, { partial: true }), { filtro: 'x' });
});

test('política de contraseñas', () => {
  assert.equal(passwordProblem('Clave-segura-9'), null);
  assert.match(passwordProblem('corta'), /8 caracteres/);
  assert.match(passwordProblem('12345678'), /común/);
  assert.match(passwordProblem('aaaaaaaaaa'), /repetir/);
  assert.match(passwordProblem('x'.repeat(73)), /demasiado larga/);
  assert.match(passwordProblem('ñ'.repeat(40)), /demasiado larga/); // 80 bytes UTF-8
  assert.match(passwordProblem('Jefe@Kanban.test', { correo: 'jefe@kanban.test' }), /correo/);
  assert.match(passwordProblem(12345678), /texto/);
});
