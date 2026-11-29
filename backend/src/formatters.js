'use strict';

/**
 * Transforman filas SQL (snake_case) al contrato JSON que consume la app Flutter.
 * Se mantienen `_id` e `id`, y los alias históricos (`name`, `startDate`...) por compatibilidad.
 */

const iso = (d) => (d ? new Date(d).toISOString() : null);

function formatUsuario(row) {
  return {
    _id: row.id,
    id: row.id,
    nombre: row.nombre,
    apellido: row.apellido,
    correo: row.correo,
    rol: row.rol,
    ciudad: row.ciudad,
    area: row.area,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function formatSolicitud(row) {
  return {
    _id: row.id,
    id: row.id,
    nombreTienda: row.nombre_tienda,
    direccion: row.direccion,
    justificacion: row.justificacion,
    estado: row.estado,
    fechaCreacion: row.fecha_creacion,
    creadoPor: row.creado_por || null,
    revisadoPor: row.revisado_por || null,
    fechaRevision: row.fecha_revision || null,
    archivo: row.tiene_archivo
      ? {
          contentType: row.archivo_content_type,
          nombreOriginal: row.archivo_nombre_original,
          data: true, // indicador ligero: el binario se descarga por /solicitudes/:id/archivo
        }
      : null,
  };
}

function formatProceso(row) {
  const inicio = iso(row.fecha_inicio);
  const fin = iso(row.fecha_fin);
  return {
    _id: row.id,
    id: row.id,
    name: row.nombre_proceso,
    nombre_proceso: row.nombre_proceso,
    startDate: inicio,
    endDate: fin,
    fecha_inicio: inicio,
    fecha_fin: fin,
    estado: row.estado,
    description: row.descripcion || '',
  };
}

function formatLista(row) {
  return {
    _id: row.id,
    id: row.id,
    titulo: row.titulo,
    orden: row.orden || 0,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function formatTarjeta(row) {
  return {
    _id: row.id,
    id: row.id,
    titulo: row.titulo,
    descripcion: row.descripcion || '',
    miembro: row.miembro || '',
    tarea: row.tarea || '',
    tiempo: row.tiempo || '',
    fechaInicio: iso(row.fecha_inicio),
    fechaVencimiento: iso(row.fecha_vencimiento),
    estado: row.estado || 'pendiente',
    fechaCompletado: iso(row.fecha_completado),
    idLista: row.id_lista,
    tiendaAsignada: row.tienda_asignada || '',
    descripcionTienda: row.descripcion_tienda || '',
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function formatGrafica(row) {
  return {
    _id: row.id,
    id: row.id,
    tipoGrafica: row.tipo_grafica,
    filtro: row.filtro,
    periodo: row.periodo || 'Semana pasada',
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

module.exports = {
  formatUsuario,
  formatSolicitud,
  formatProceso,
  formatLista,
  formatTarjeta,
  formatGrafica,
};
