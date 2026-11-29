'use strict';

const crypto = require('node:crypto');

const usuarios = require('../repositories/usuarios');
const { passwordProblem } = require('../validation/password');

/** Contraseña de las cuentas demo (SOLO desarrollo; la configuración prohíbe SEED_DEMO_DATA en producción). */
const DEMO_PASSWORD = 'KanbanDemo2026!';

/**
 * Crea el primer Supervisor a partir de ADMIN_EMAIL / ADMIN_PASSWORD si todavía no existe ninguno.
 * Es idempotente: tras el primer arranque se pueden quitar esas variables del entorno.
 */
async function ensureAdmin({ pool, passwords, config, logger }) {
  const { adminEmail, adminPassword, adminName, adminLastName } = config.bootstrap;
  if (!adminEmail) return;

  const { rows } = await pool.query(
    "SELECT COUNT(*)::int AS n FROM usuarios WHERE rol = 'Supervisor'",
  );
  if (rows[0].n > 0) return;

  const problem = passwordProblem(adminPassword, { correo: adminEmail });
  if (problem) throw new Error(`ADMIN_PASSWORD no es válida: ${problem}`);

  await usuarios.create(pool, {
    id: crypto.randomUUID(),
    nombre: adminName,
    apellido: adminLastName,
    correo: adminEmail.toLowerCase(),
    contrasenaHash: await passwords.hash(adminPassword),
    rol: 'Supervisor',
    ciudad: 'Quito',
    area: 'Operaciones',
  });
  logger.info(
    `Usuario Supervisor inicial creado: ${adminEmail}. Cambia o retira ADMIN_PASSWORD del entorno.`,
  );
}

const DEMO_USERS = [
  ['Admin', 'Supervisor', 'admin@kanban.test', 'Supervisor', 'Operaciones'],
  ['Carlos', 'Operaciones', 'op@kanban.test', 'Op', 'Operaciones'],
  ['Ana', 'Arquitectura', 'ar@kanban.test', 'A.R', 'Operaciones'],
  ['Luis', 'Contabilidad', 'cont@kanban.test', 'Cont', 'Ventas'],
  ['María', 'Experiencia', 'cx@kanban.test', 'CX', 'Marketing'],
  ['Pedro', 'ServiceDesk', 'sd@kanban.test', 'SD', 'TI'],
  ['Sofía', 'RedesSIR', 'sir@kanban.test', 'SIR', 'TI'],
  ['Diego', 'Software', 'swt@kanban.test', 'SWT', 'TI'],
  ['Técnico', 'AR', 'ar_user@kanban.test', 'A.R_USER', 'Operaciones'],
  ['Analista', 'Contable', 'cont_user@kanban.test', 'Cont_USER', 'Ventas'],
  ['Soporte', 'SD', 'sd_user@kanban.test', 'SD_USER', 'TI'],
  ['Especialista', 'CX', 'cx_user@kanban.test', 'CX_USER', 'Marketing'],
  ['Técnico', 'SIR', 'sir_user@kanban.test', 'SIR_USER', 'TI'],
  ['Desarrollador', 'SWT', 'swt_user@kanban.test', 'SWT_USER', 'TI'],
];

/**
 * Datos de demostración (usuarios de todos los roles + un proceso con listas y tarjetas).
 * Solo desarrollo, y solo si la tabla de usuarios está vacía.
 */
async function seedDemoData({ pool, passwords, logger }) {
  if ((await usuarios.count(pool)) > 0) return;

  const hash = await passwords.hash(DEMO_PASSWORD);
  for (const [nombre, apellido, correo, rol, area] of DEMO_USERS) {
    await usuarios.create(pool, {
      id: crypto.randomUUID(),
      nombre,
      apellido,
      correo,
      contrasenaHash: hash,
      rol,
      ciudad: 'Quito',
      area,
    });
  }
  logger.warn(`Usuarios DEMO creados (contraseña: ${DEMO_PASSWORD}). No uses esto en producción.`);

  const { rows } = await pool.query('SELECT COUNT(*)::int AS n FROM procesos');
  if (rows[0].n > 0) return;

  const procName = 'Tienda Demo Norte';
  const now = new Date();
  const day = 24 * 60 * 60 * 1000;
  await pool.query(
    `INSERT INTO procesos (id, nombre_proceso, fecha_inicio, fecha_fin, estado, descripcion)
     VALUES ($1, $2, $3, $4, 'en proceso', 'Apertura de tienda piloto')`,
    [crypto.randomUUID(), procName, now, new Date(now.getTime() + 30 * day)],
  );
  const listaPlaneacion = crypto.randomUUID();
  const listaEjecucion = crypto.randomUUID();
  await pool.query(
    `INSERT INTO listas (id, nombre_proceso, titulo, orden)
     VALUES ($1, $2, 'Planeación e Infraestructura', 1), ($3, $2, 'Instalación TI y Equipos', 2)`,
    [listaPlaneacion, procName, listaEjecucion],
  );
  const due = new Date(now.getTime() + 5 * day);
  await pool.query(
    `INSERT INTO tarjetas (id, nombre_proceso, id_lista, titulo, descripcion, miembro, estado, fecha_inicio, fecha_vencimiento)
     VALUES
       ($1, $2, $3, 'Aprobación de planos y obra civil', 'Revisión de planos del local comercial', 'Infraestructura', 'en_progreso', $4, $5),
       ($6, $2, $3, 'Presupuesto y permisos municipales', 'Validación financiera de apertura', 'Contabilidad', 'pendiente', $4, $5),
       ($7, $2, $8, 'Configuración de POS y red de tienda', 'Instalación de puntos de red y cajas', 'DSI, Redes', 'pendiente', $4, $5)`,
    [
      crypto.randomUUID(),
      procName,
      listaPlaneacion,
      now,
      due,
      crypto.randomUUID(),
      crypto.randomUUID(),
      listaEjecucion,
    ],
  );
  logger.info(`Proceso demo "${procName}" creado.`);
}

module.exports = { ensureAdmin, seedDemoData, DEMO_PASSWORD, DEMO_USERS };
