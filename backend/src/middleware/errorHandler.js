'use strict';

const { toAppError, notFound } = require('../errors');

/** Envuelve handlers async para que los rechazos lleguen al manejador de errores (Express 4). */
const asyncHandler = (fn) => (req, res, next) => {
  Promise.resolve(fn(req, res, next)).catch(next);
};

/** 404 para rutas inexistentes. */
function notFoundHandler(req, res, next) {
  next(notFound('Ruta no encontrada'));
}

/**
 * Manejador central de errores. Formato de respuesta:
 *   { error: "mensaje legible", code: "CODIGO", details?: {...}, requestId }
 * Los 5xx nunca exponen detalles internos.
 */
function errorHandler({ logger }) {
  return (err, req, res, next) => {
    const appError = toAppError(err);
    const log = req.log || logger;

    if (appError.status >= 500) {
      log.error('error no controlado', {
        err: appError.cause || appError,
        path: req.originalUrl.split('?')[0],
      });
    } else if (appError.status === 401 || appError.status === 403) {
      log.warn('acceso denegado', { code: appError.code, status: appError.status });
    }

    if (res.headersSent) return next(err);

    if (appError.headers) res.set(appError.headers);
    const body = { error: appError.message, code: appError.code };
    if (appError.details !== undefined) body.details = appError.details;
    if (req.id) body.requestId = req.id;
    return res.status(appError.status).json(body);
  };
}

module.exports = { asyncHandler, notFoundHandler, errorHandler };
