'use strict';

/**
 * Modelo de permisos. Es el ÚNICO lugar donde se decide qué rol puede hacer qué.
 * Para endurecer o relajar permisos, edita este archivo (y sus tests).
 *
 * Roles:
 *  - Supervisor: control total.
 *  - Op: operaciones (tablero completo).
 *  - A.R, Cont, CX, SD, SIR, SWT: administradores de departamento; gestionan su equipo `<ROL>_USER`.
 *  - *_USER: usuarios operativos de cada departamento, sin administración de usuarios.
 */

const ROLES = Object.freeze([
  'Supervisor',
  'Op',
  'A.R',
  'Cont',
  'CX',
  'SD',
  'SIR',
  'SWT',
  'A.R_USER',
  'Cont_USER',
  'CX_USER',
  'SD_USER',
  'SIR_USER',
  'SWT_USER',
]);

/** Administrador de departamento -> rol de su equipo. */
const TEAM_ROLE = Object.freeze({
  'A.R': 'A.R_USER',
  Cont: 'Cont_USER',
  CX: 'CX_USER',
  SD: 'SD_USER',
  SIR: 'SIR_USER',
  SWT: 'SWT_USER',
});

/** Marcador: cualquier usuario autenticado. */
const ANY = '*';

const PERMISSIONS = Object.freeze({
  // Solicitudes de apertura: las crea Arquitectura, las revisa Contabilidad.
  solicitudes: Object.freeze({
    create: ['Supervisor', 'A.R', 'A.R_USER'],
    read: ['Supervisor', 'A.R', 'A.R_USER', 'Cont', 'Cont_USER'],
    review: ['Supervisor', 'Cont', 'Cont_USER'],
    delete: ['Supervisor', 'Cont', 'Cont_USER'],
  }),
  // Procesos, listas, tarjetas y gráficas: hoy la app permite operarlos a todos los roles
  // autenticados. Si el negocio decide restringir (p. ej. borrar procesos solo Supervisor/Op),
  // cambia ANY por la lista de roles correspondiente.
  procesos: Object.freeze({
    read: ANY,
    write: ANY,
    delete: ANY,
  }),
});

/** Roles de usuario que `actorRole` puede crear/editar/eliminar. */
function manageableRoles(actorRole) {
  if (actorRole === 'Supervisor') return [...ROLES];
  const team = TEAM_ROLE[actorRole];
  return team ? [team] : [];
}

function canManageRole(actorRole, targetRole) {
  return manageableRoles(actorRole).includes(targetRole);
}

function isAllowed(rule, role) {
  return rule === ANY || (Array.isArray(rule) && rule.includes(role));
}

module.exports = { ROLES, TEAM_ROLE, ANY, PERMISSIONS, manageableRoles, canManageRole, isAllowed };
