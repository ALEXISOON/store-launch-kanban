'use strict';

const { Collector, defined } = require('./primitives');
const { passwordProblem } = require('./password');
const { ROLES } = require('../policies');

const CIUDADES = Object.freeze(['Quito', 'Calderón', 'Tumbaco', 'Pomasqui', 'Centro Historico']);
const AREAS = Object.freeze(['Ventas', 'Marketing', 'TI', 'Recursos Humanos', 'Operaciones']);
const ESTADOS_SOLICITUD = Object.freeze(['pendiente', 'aprobada', 'rechazada', 'en revisión']);
const ESTADOS_PROCESO = Object.freeze(['pendiente', 'en proceso', 'hecho']);
const ESTADOS_TARJETA = Object.freeze(['pendiente', 'en_progreso', 'hecho']);

/** Versiones antiguas de la app enviaban 'echo' (typo) en lugar de 'hecho'. */
const normalizeEstadoProceso = (v) => (v === 'echo' ? 'hecho' : v);

/** Acepta `contraseña` (contrato de la app) o `contrasena`. */
const passwordField = (body) => (body.contraseña !== undefined ? 'contraseña' : 'contrasena');

function parseLogin(body) {
  const c = new Collector(body);
  const correo = c.string('correo', 'El correo', { required: true, max: 150 });
  const field = passwordField(c.body);
  const contrasena = c.string(field, 'La contraseña', {
    required: true,
    max: 200,
    allowEmpty: false,
  });
  c.done();
  // La contraseña se usa tal cual (sin recortar espacios): c.string recorta, así que releemos.
  return { correo: correo.toLowerCase(), contrasena: c.body[field] ?? contrasena };
}

function parseRegistro(body) {
  const c = new Collector(body);
  const data = {
    nombre: c.string('nombre', 'El nombre', { required: true, max: 100 }),
    apellido: c.string('apellido', 'El apellido', { required: true, max: 100 }),
    correo: c.email('correo', 'El correo', { required: true }),
    rol: c.oneOf('rol', 'El rol', ROLES, { required: true }),
    ciudad: c.oneOf('ciudad', 'La ciudad', CIUDADES, { required: true }),
    area: c.oneOf('area', 'El área', AREAS, { required: true }),
  };
  const field = passwordField(c.body);
  const raw = c.body[field];
  if (raw === undefined || raw === null || raw === '') {
    c.fail(field, 'La contraseña es obligatoria');
  } else {
    const problem = passwordProblem(raw, { correo: data.correo });
    if (problem) c.fail(field, problem);
  }
  c.done();
  return { ...data, contrasena: raw };
}

function parseUsuarioUpdate(body) {
  const c = new Collector(body);
  const data = defined({
    nombre: c.string('nombre', 'El nombre', { max: 100 }),
    apellido: c.string('apellido', 'El apellido', { max: 100 }),
    correo: c.email('correo', 'El correo'),
    rol: c.oneOf('rol', 'El rol', ROLES),
    ciudad: c.oneOf('ciudad', 'La ciudad', CIUDADES),
    area: c.oneOf('area', 'El área', AREAS),
  });
  const field = passwordField(c.body);
  const raw = c.body[field];
  let contrasena;
  // Contraseña vacía o ausente = no cambiarla.
  if (raw !== undefined && raw !== null && !(typeof raw === 'string' && raw.trim() === '')) {
    const problem = passwordProblem(raw, { correo: data.correo });
    if (problem) c.fail(field, problem);
    else contrasena = raw;
  }
  c.done();
  return { ...data, ...(contrasena !== undefined ? { contrasena } : {}) };
}

function parseSolicitudCreate(body) {
  const c = new Collector(body);
  const data = {
    nombreTienda: c.string('nombreTienda', 'El nombre de la tienda', { required: true, max: 150 }),
    direccion: c.string('direccion', 'La dirección', { required: true, max: 500 }),
    justificacion: c.string('justificacion', 'La justificación', { required: true, max: 5000 }),
  };
  c.done();
  // El estado inicial siempre es 'pendiente': quien crea no puede auto-aprobarse.
  return data;
}

function parseSolicitudEstado(body) {
  const c = new Collector(body);
  const estado = c.oneOf('estado', 'El estado', ESTADOS_SOLICITUD, { required: true });
  c.done();
  return { estado };
}

function parseProcesoCreate(body) {
  const c = new Collector(body);
  const data = {
    nombre: c.string('nombre', 'El nombre del proceso', { required: true, max: 150 }),
    fechaInicio: c.date('fechaInicio', 'La fecha de inicio', { required: true }),
    fechaFin: c.date('fechaFin', 'La fecha de fin', { required: true }),
    estado: c.oneOf('estado', 'El estado', [...ESTADOS_PROCESO], {
      normalize: normalizeEstadoProceso,
    }),
  };
  c.done();
  return defined(data);
}

function parseProcesoUpdate(body) {
  const c = new Collector(body);
  const data = defined({
    nombre: c.string('nombre', 'El nombre del proceso', { max: 150 }),
    fechaInicio: c.date('fechaInicio', 'La fecha de inicio'),
    fechaFin: c.date('fechaFin', 'La fecha de fin'),
    estado: c.oneOf('estado', 'El estado', [...ESTADOS_PROCESO], {
      normalize: normalizeEstadoProceso,
    }),
  });
  c.done();
  return data;
}

function parseLista(body, { partial = false } = {}) {
  const c = new Collector(body);
  const data = defined({
    titulo: c.string('titulo', 'El título', { required: !partial, max: 150 }),
    orden: c.integer('orden', 'El orden', { min: 0, max: 100000 }),
  });
  c.done();
  return data;
}

function parseTarjeta(body, { partial = false } = {}) {
  const c = new Collector(body);
  const data = defined({
    titulo: c.string('titulo', 'El título', { required: !partial, max: 255 }),
    descripcion: c.string('descripcion', 'La descripción', { max: 10000, allowEmpty: true }),
    miembro: c.string('miembro', 'El miembro', { max: 1000, allowEmpty: true }),
    tarea: c.string('tarea', 'La tarea', { max: 2000, allowEmpty: true }),
    tiempo: c.string('tiempo', 'El tiempo', { max: 100, allowEmpty: true }),
    fechaInicio: c.date('fechaInicio', 'La fecha de inicio', { nullable: true }),
    fechaVencimiento: c.date('fechaVencimiento', 'La fecha de vencimiento', { nullable: true }),
    fechaCompletado: c.date('fechaCompletado', 'La fecha de completado', { nullable: true }),
    estado: c.oneOf('estado', 'El estado', ESTADOS_TARJETA),
    idLista: c.uuid('idLista', 'La lista', { required: !partial }),
    tiendaAsignada: c.string('tiendaAsignada', 'La tienda asignada', {
      max: 150,
      allowEmpty: true,
    }),
    descripcionTienda: c.string('descripcionTienda', 'La descripción de la tienda', {
      max: 5000,
      allowEmpty: true,
    }),
  });
  c.done();
  return data;
}

function parseGrafica(body, { partial = false } = {}) {
  const c = new Collector(body);
  const data = defined({
    tipoGrafica: c.string('tipoGrafica', 'El tipo de gráfica', { required: false, max: 100 }),
    filtro: c.string('filtro', 'El filtro', { required: false, max: 100 }),
    periodo: c.string('periodo', 'El periodo', { required: false, max: 100 }),
  });
  c.done();
  if (!partial) {
    return {
      tipoGrafica: data.tipoGrafica || 'Barras',
      filtro: data.filtro || 'estado',
      periodo: data.periodo || 'Semana pasada',
    };
  }
  return data;
}

module.exports = {
  CIUDADES,
  AREAS,
  ESTADOS_SOLICITUD,
  ESTADOS_PROCESO,
  ESTADOS_TARJETA,
  parseLogin,
  parseRegistro,
  parseUsuarioUpdate,
  parseSolicitudCreate,
  parseSolicitudEstado,
  parseProcesoCreate,
  parseProcesoUpdate,
  parseLista,
  parseTarjeta,
  parseGrafica,
};
