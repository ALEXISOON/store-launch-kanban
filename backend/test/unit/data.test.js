'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const f = require('../../src/formatters');
const { buildUpdate } = require('../../src/repositories/children');
const { listMigrations, FILE_RE } = require('../../src/db/migrate');

test('formatProceso: conserva alias históricos que usa la app Flutter', () => {
  const p = f.formatProceso({
    id: 'i',
    nombre_proceso: 'Tienda X',
    fecha_inicio: '2026-01-01T00:00:00Z',
    fecha_fin: new Date('2026-02-01T00:00:00Z'),
    estado: 'hecho',
    descripcion: null,
  });
  assert.equal(p._id, 'i');
  assert.equal(p.name, 'Tienda X');
  assert.equal(p.nombre_proceso, 'Tienda X');
  assert.equal(p.startDate, '2026-01-01T00:00:00.000Z');
  assert.equal(p.fecha_fin, '2026-02-01T00:00:00.000Z');
  assert.equal(p.description, '');
});

test('formatTarjeta: fechas nulas y valores por defecto', () => {
  const t = f.formatTarjeta({
    id: 'x',
    titulo: 'T',
    id_lista: 'L',
    fecha_inicio: null,
    estado: null,
  });
  assert.equal(t.fechaInicio, null);
  assert.equal(t.estado, 'pendiente');
  assert.equal(t.idLista, 'L');
  assert.equal(t.miembro, '');
});

test('formatSolicitud: no expone el binario, solo un indicador', () => {
  const s = f.formatSolicitud({
    id: 'i',
    nombre_tienda: 'T',
    estado: 'pendiente',
    tiene_archivo: true,
    archivo_content_type: 'application/pdf',
    archivo_nombre_original: 'a.pdf',
    archivo_data: Buffer.from('SECRETO'),
  });
  assert.deepEqual(s.archivo, {
    contentType: 'application/pdf',
    nombreOriginal: 'a.pdf',
    data: true,
  });
  assert.ok(!JSON.stringify(s).includes('SECRETO'));
  assert.equal(f.formatSolicitud({ id: 'i', tiene_archivo: false }).archivo, null);
});

test('formatUsuario: nunca incluye la contraseña', () => {
  const u = f.formatUsuario({
    id: 'i',
    nombre: 'A',
    contrasena: 'HASH',
    password_changed_at: new Date(),
  });
  assert.ok(!('contrasena' in u));
  assert.ok(!JSON.stringify(u).includes('HASH'));
});

test('buildUpdate: solo columnas de la lista blanca, parámetros posicionales', () => {
  const q = buildUpdate(
    'tarjetas',
    { titulo: 'titulo', fechaInicio: 'fecha_inicio' },
    { titulo: 'x', fechaInicio: null, evil: '1; DROP TABLE tarjetas', 'titulo = 1 --': 'y' },
    'ID',
    'PROC',
  );
  assert.equal(
    q.text,
    'UPDATE tarjetas SET titulo = $1, fecha_inicio = $2, updated_at = NOW() WHERE id = $3 AND nombre_proceso = $4 RETURNING *',
  );
  assert.deepEqual(q.values, ['x', null, 'ID', 'PROC']);
  assert.ok(!/evil|DROP/i.test(q.text));
});

test('buildUpdate: patch vacío solo toca updated_at', () => {
  const q = buildUpdate('listas', { titulo: 'titulo' }, {}, 'ID', 'P');
  assert.equal(
    q.text,
    'UPDATE listas SET updated_at = NOW() WHERE id = $1 AND nombre_proceso = $2 RETURNING *',
  );
});

test('listMigrations: ordena por versión e ignora archivos ajenos', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'mig-'));
  for (const n of [
    '010_b.sql',
    '002_hardening.sql',
    '001_initial_schema.sql',
    'README.md',
    'x_bad.sql',
    '3_corta.sql',
  ]) {
    fs.writeFileSync(path.join(dir, n), '-- sql');
  }
  const list = listMigrations(dir);
  assert.deepEqual(
    list.map((m) => m.version),
    ['001', '002', '010'],
  );
  assert.equal(list[1].name, 'hardening');
  assert.equal(FILE_RE.test('001_ok.sql'), true);
});

test('las migraciones reales del proyecto están numeradas sin huecos ni duplicados', () => {
  const list = listMigrations(path.join(__dirname, '..', '..', 'migrations'));
  assert.ok(list.length >= 2);
  list.forEach((m, i) => assert.equal(Number(m.version), i + 1));
});
