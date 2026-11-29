'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  ROLES,
  manageableRoles,
  canManageRole,
  isAllowed,
  PERMISSIONS,
  ANY,
} = require('../../src/policies');

test('Supervisor gestiona todos los roles', () => {
  assert.deepEqual(manageableRoles('Supervisor').sort(), [...ROLES].sort());
});

test('cada administrador de departamento gestiona solo su equipo', () => {
  const pairs = {
    'A.R': 'A.R_USER',
    Cont: 'Cont_USER',
    CX: 'CX_USER',
    SD: 'SD_USER',
    SIR: 'SIR_USER',
    SWT: 'SWT_USER',
  };
  for (const [admin, team] of Object.entries(pairs)) {
    assert.deepEqual(manageableRoles(admin), [team]);
    assert.equal(canManageRole(admin, team), true);
    assert.equal(canManageRole(admin, 'Supervisor'), false);
    assert.equal(canManageRole(admin, admin), false);
  }
  assert.equal(canManageRole('SD', 'CX_USER'), false);
});

test('Op y los *_USER no gestionan usuarios; roles desconocidos tampoco', () => {
  for (const r of [
    'Op',
    'SD_USER',
    'A.R_USER',
    'Cont_USER',
    'CX_USER',
    'SIR_USER',
    'SWT_USER',
    'Intruso',
    undefined,
  ]) {
    assert.deepEqual(manageableRoles(r), [], String(r));
  }
});

test('solicitudes: A.R crea, Cont revisa; nadie más', () => {
  const p = PERMISSIONS.solicitudes;
  assert.equal(isAllowed(p.create, 'A.R'), true);
  assert.equal(isAllowed(p.create, 'Cont'), false);
  assert.equal(isAllowed(p.review, 'Cont_USER'), true);
  assert.equal(isAllowed(p.review, 'A.R'), false);
  assert.equal(isAllowed(p.review, 'Op'), false);
  assert.equal(isAllowed(p.read, 'Supervisor'), true);
  assert.equal(isAllowed(p.delete, 'SD'), false);
});

test('ANY permite a cualquier rol; reglas inválidas deniegan', () => {
  assert.equal(isAllowed(ANY, 'Op'), true);
  assert.equal(isAllowed(undefined, 'Op'), false);
  assert.equal(isAllowed([], 'Op'), false);
});

test('los permisos están congelados', () => {
  assert.throws(() => {
    'use strict';
    PERMISSIONS.solicitudes.create = ['*'];
  }, TypeError);
});
