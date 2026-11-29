'use strict';

const crypto = require('node:crypto');
const express = require('express');

const solicitudes = require('../repositories/solicitudes');
const { asyncHandler } = require('../middleware/errorHandler');
const { authorize } = require('../middleware/auth');
const { badRequest, notFound } = require('../errors');
const { PERMISSIONS } = require('../policies');
const { formatSolicitud } = require('../formatters');
const { parseSolicitudCreate, parseSolicitudEstado } = require('../validation/schemas');
const { inspectUpload } = require('../validation/upload');
const { requireUuid } = require('./util');

const P = PERMISSIONS.solicitudes;

/**
 * /solicitudes: las crea Arquitectura (A.R), las revisa Contabilidad (Cont); el Supervisor puede todo.
 */
function solicitudesRouter({ pool, authenticate, upload }) {
  const router = express.Router();
  router.use(authenticate);

  router.post(
    '/',
    authorize(P.create),
    upload.single('archivo'),
    asyncHandler(async (req, res) => {
      const data = parseSolicitudCreate(req.body);
      let file = {};
      if (req.file) {
        const info = inspectUpload(req.file.buffer, req.file.originalname);
        if (!info.ok) throw badRequest(info.reason);
        file = {
          archivoData: req.file.buffer,
          archivoMime: info.mime,
          archivoNombre: info.filename,
        };
      }
      const row = await solicitudes.create(pool, {
        id: crypto.randomUUID(),
        ...data,
        ...file,
        creadoPor: req.user.id,
      });
      req.log.info('solicitud creada', { solicitudId: row.id, conArchivo: Boolean(req.file) });
      res.status(201).json(formatSolicitud(row));
    }),
  );

  router.get(
    '/',
    authorize(P.read),
    asyncHandler(async (req, res) => {
      res.json((await solicitudes.list(pool)).map(formatSolicitud));
    }),
  );

  // Debe declararse antes de '/:id'.
  router.get(
    '/:id/archivo',
    authorize(P.read),
    asyncHandler(async (req, res) => {
      const id = requireUuid(req.params.id, 'El id de la solicitud');
      const file = await solicitudes.getFile(pool, id);
      if (!file || !file.archivo_data) throw notFound('Archivo no encontrado');
      // res.attachment construye Content-Disposition seguro (RFC 6266/5987).
      res.attachment(file.archivo_nombre_original || 'documento');
      res.set('Content-Type', file.archivo_content_type || 'application/octet-stream');
      res.set('Content-Length', String(file.archivo_data.length));
      res.send(file.archivo_data);
    }),
  );

  router.get(
    '/:id',
    authorize(P.read),
    asyncHandler(async (req, res) => {
      const id = requireUuid(req.params.id, 'El id de la solicitud');
      const row = await solicitudes.findById(pool, id);
      if (!row) throw notFound('Solicitud no encontrada');
      res.json(formatSolicitud(row));
    }),
  );

  router.patch(
    '/:id',
    authorize(P.review),
    asyncHandler(async (req, res) => {
      const id = requireUuid(req.params.id, 'El id de la solicitud');
      const { estado } = parseSolicitudEstado(req.body);
      const row = await solicitudes.updateEstado(pool, id, estado, req.user.id);
      if (!row) throw notFound('Solicitud no encontrada');
      req.log.info('solicitud revisada', { solicitudId: id, estado });
      res.json(formatSolicitud(row));
    }),
  );

  router.delete(
    '/:id',
    authorize(P.delete),
    asyncHandler(async (req, res) => {
      const id = requireUuid(req.params.id, 'El id de la solicitud');
      if (!(await solicitudes.remove(pool, id))) throw notFound('Solicitud no encontrada');
      req.log.info('solicitud eliminada', { solicitudId: id });
      res.json({ message: 'Solicitud eliminada correctamente' });
    }),
  );

  return router;
}

module.exports = { solicitudesRouter };
