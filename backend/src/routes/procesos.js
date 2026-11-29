'use strict';

const crypto = require('node:crypto');
const express = require('express');

const procesos = require('../repositories/procesos');
const { listas, tarjetas, graficas } = require('../repositories/children');
const { asyncHandler } = require('../middleware/errorHandler');
const { authorize } = require('../middleware/auth');
const { badRequest, notFound } = require('../errors');
const { PERMISSIONS } = require('../policies');
const { formatProceso, formatLista, formatTarjeta, formatGrafica } = require('../formatters');
const {
  parseProcesoCreate,
  parseProcesoUpdate,
  parseLista,
  parseTarjeta,
  parseGrafica,
} = require('../validation/schemas');
const { requireUuid } = require('./util');

const P = PERMISSIONS.procesos;

/**
 * /procesos y sus colecciones anidadas (listas, tarjetas, gráficas).
 * Los procesos se identifican por nombre (así lo hace la app), por lo que el nombre llega
 * URL-codificado y Express lo decodifica en `req.params.processName`.
 */
function procesosRouter({ pool, authenticate }) {
  const router = express.Router();
  router.use(authenticate);

  /** Garantiza que el proceso exista (404 si no). */
  async function requireProceso(name) {
    const proceso = await procesos.findByName(pool, name);
    if (!proceso) throw notFound(`Proceso '${name}' no encontrado`);
    return proceso;
  }

  // ------------------------------------------------------------------ procesos

  router.get(
    '/',
    authorize(P.read),
    asyncHandler(async (req, res) => {
      res.json((await procesos.list(pool)).map(formatProceso));
    }),
  );

  router.post(
    '/',
    authorize(P.write),
    asyncHandler(async (req, res) => {
      const data = parseProcesoCreate(req.body);
      const existing = await procesos.findByName(pool, data.nombre);
      if (existing) {
        // La app usa `nombreColeccion` de esta respuesta para abrir el proceso ya existente.
        return res.status(409).json({
          error: `El proceso con el nombre '${data.nombre}' ya existe.`,
          code: 'CONFLICT',
          nombreColeccion: data.nombre,
          proceso: formatProceso(existing),
          requestId: req.id,
        });
      }
      const row = await procesos.create(pool, { id: crypto.randomUUID(), ...data });
      req.log.info('proceso creado', { proceso: row.nombre_proceso });
      return res.status(201).json({
        mensaje: `Proceso '${row.nombre_proceso}' creado exitosamente.`,
        nombreColeccion: row.nombre_proceso,
        proceso: formatProceso(row),
      });
    }),
  );

  router.get(
    '/:processName',
    authorize(P.read),
    asyncHandler(async (req, res) => {
      res.json(formatProceso(await requireProceso(req.params.processName)));
    }),
  );

  router.put(
    '/:oldName',
    authorize(P.write),
    asyncHandler(async (req, res) => {
      const { oldName } = req.params;
      const patch = parseProcesoUpdate(req.body);
      if (Object.keys(patch).length === 0) throw badRequest('No hay campos para actualizar');
      await requireProceso(oldName);
      if (
        patch.nombre &&
        patch.nombre !== oldName &&
        (await procesos.findByName(pool, patch.nombre))
      ) {
        return res.status(409).json({
          error: 'Ya existe un proceso con este nombre',
          code: 'CONFLICT',
          requestId: req.id,
        });
      }
      const row = await procesos.update(pool, oldName, patch);
      if (!row) throw notFound(`Proceso '${oldName}' no encontrado`);
      return res.json({ message: 'Proceso actualizado exitosamente', proceso: formatProceso(row) });
    }),
  );

  router.delete(
    '/:processName',
    authorize(P.delete),
    asyncHandler(async (req, res) => {
      const { processName } = req.params;
      if (!(await procesos.remove(pool, processName))) {
        throw notFound(`Proceso '${processName}' no encontrado`);
      }
      req.log.info('proceso eliminado', { proceso: processName });
      res.json({ message: `Proceso '${processName}' y sus datos asociados han sido eliminados.` });
    }),
  );

  // --------------------------------------------------------------------- listas

  router.get(
    '/:processName/lists',
    authorize(P.read),
    asyncHandler(async (req, res) => {
      res.json((await listas.listByProceso(pool, req.params.processName)).map(formatLista));
    }),
  );

  router.post(
    '/:processName/lists',
    authorize(P.write),
    asyncHandler(async (req, res) => {
      const { processName } = req.params;
      const data = parseLista(req.body);
      await requireProceso(processName);
      const row = await listas.create(pool, {
        id: crypto.randomUUID(),
        proceso: processName,
        titulo: data.titulo,
        orden: data.orden,
      });
      res.status(201).json(formatLista(row));
    }),
  );

  router.put(
    '/:processName/lists/:listId',
    authorize(P.write),
    asyncHandler(async (req, res) => {
      const { processName } = req.params;
      const listId = requireUuid(req.params.listId, 'El id de la lista');
      const patch = parseLista(req.body, { partial: true });
      const row = await listas.update(pool, processName, listId, patch);
      if (!row) throw notFound('Lista no encontrada');
      res.json(formatLista(row));
    }),
  );

  router.delete(
    '/:processName/lists/:listId',
    authorize(P.delete),
    asyncHandler(async (req, res) => {
      const listId = requireUuid(req.params.listId, 'El id de la lista');
      if (!(await listas.remove(pool, req.params.processName, listId))) {
        throw notFound('Lista no encontrada');
      }
      res.json({ mensaje: 'Lista y sus tarjetas eliminadas exitosamente.' });
    }),
  );

  // ------------------------------------------------------------------- tarjetas

  router.get(
    '/:processName/cards',
    authorize(P.read),
    asyncHandler(async (req, res) => {
      res.json((await tarjetas.listByProceso(pool, req.params.processName)).map(formatTarjeta));
    }),
  );

  router.post(
    '/:processName/cards',
    authorize(P.write),
    asyncHandler(async (req, res) => {
      const { processName } = req.params;
      const data = parseTarjeta(req.body);
      await requireProceso(processName);
      if (!(await listas.findInProceso(pool, processName, data.idLista))) {
        throw badRequest('La lista indicada no existe en este proceso');
      }
      const row = await tarjetas.create(pool, {
        id: crypto.randomUUID(),
        proceso: processName,
        ...data,
      });
      res.status(201).json(formatTarjeta(row));
    }),
  );

  router.put(
    '/:processName/cards/:cardId',
    authorize(P.write),
    asyncHandler(async (req, res) => {
      const { processName } = req.params;
      const cardId = requireUuid(req.params.cardId, 'El id de la tarjeta');
      const patch = parseTarjeta(req.body, { partial: true });

      const current = await tarjetas.findInProceso(pool, processName, cardId);
      if (!current) throw notFound('Tarjeta no encontrada');

      if (patch.idLista && patch.idLista !== current.id_lista) {
        if (!(await listas.findInProceso(pool, processName, patch.idLista))) {
          throw badRequest('La lista indicada no existe en este proceso');
        }
      }

      // Fecha de completado: explícita si el cliente la envía; si no, se deduce del estado.
      if (patch.fechaCompletado === undefined) {
        const nuevoEstado = patch.estado ?? current.estado;
        if (nuevoEstado === 'hecho' && !current.fecha_completado)
          patch.fechaCompletado = new Date();
        else if (nuevoEstado !== 'hecho' && current.fecha_completado) patch.fechaCompletado = null;
      }

      const row = await tarjetas.update(pool, processName, cardId, patch);
      if (!row) throw notFound('Tarjeta no encontrada');
      res.json(formatTarjeta(row));
    }),
  );

  router.delete(
    '/:processName/cards/:cardId',
    authorize(P.delete),
    asyncHandler(async (req, res) => {
      const cardId = requireUuid(req.params.cardId, 'El id de la tarjeta');
      if (!(await tarjetas.remove(pool, req.params.processName, cardId))) {
        throw notFound('Tarjeta no encontrada');
      }
      res.json({ mensaje: 'Tarjeta eliminada exitosamente.' });
    }),
  );

  // ------------------------------------------------------------------- gráficas

  router.get(
    '/:processName/graficas',
    authorize(P.read),
    asyncHandler(async (req, res) => {
      res.json((await graficas.listByProceso(pool, req.params.processName)).map(formatGrafica));
    }),
  );

  router.post(
    '/:processName/graficas',
    authorize(P.write),
    asyncHandler(async (req, res) => {
      const { processName } = req.params;
      const data = parseGrafica(req.body);
      await requireProceso(processName);
      const row = await graficas.create(pool, {
        id: crypto.randomUUID(),
        proceso: processName,
        ...data,
      });
      res.status(201).json(formatGrafica(row));
    }),
  );

  router.put(
    '/:processName/graficas/:graficaId',
    authorize(P.write),
    asyncHandler(async (req, res) => {
      const graficaId = requireUuid(req.params.graficaId, 'El id de la gráfica');
      const patch = parseGrafica(req.body, { partial: true });
      const row = await graficas.update(pool, req.params.processName, graficaId, patch);
      if (!row) throw notFound('Gráfica no encontrada');
      res.json(formatGrafica(row));
    }),
  );

  router.delete(
    '/:processName/graficas/:graficaId',
    authorize(P.delete),
    asyncHandler(async (req, res) => {
      const graficaId = requireUuid(req.params.graficaId, 'El id de la gráfica');
      if (!(await graficas.remove(pool, req.params.processName, graficaId))) {
        throw notFound('Gráfica no encontrada');
      }
      res.json({ mensaje: 'Gráfica eliminada exitosamente.' });
    }),
  );

  return router;
}

module.exports = { procesosRouter };
