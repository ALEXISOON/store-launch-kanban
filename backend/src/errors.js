'use strict';

/**
 * Errores de aplicación y traducción de errores técnicos (pg, body-parser, multer)
 * a respuestas HTTP seguras. Nada de lo que sale de aquí expone detalles internos.
 */

class AppError extends Error {
  /**
   * @param {number} status Código HTTP.
   * @param {string} message Mensaje legible para el usuario final (español).
   * @param {{code?: string, details?: unknown, cause?: unknown, headers?: Record<string,string>}} [opts]
   */
  constructor(status, message, { code = 'ERROR', details, cause, headers } = {}) {
    super(message, cause ? { cause } : undefined);
    this.name = 'AppError';
    this.status = status;
    this.code = code;
    this.details = details;
    this.headers = headers;
  }
}

const badRequest = (message, details) =>
  new AppError(400, message, { code: 'BAD_REQUEST', details });
const unauthorized = (message = 'No autenticado', code = 'UNAUTHENTICATED') =>
  new AppError(401, message, { code });
const forbidden = (message = 'No tienes permisos para realizar esta acción') =>
  new AppError(403, message, { code: 'FORBIDDEN' });
const notFound = (message = 'Recurso no encontrado') =>
  new AppError(404, message, { code: 'NOT_FOUND' });
const conflict = (message, details) => new AppError(409, message, { code: 'CONFLICT', details });
const payloadTooLarge = (message = 'La solicitud es demasiado grande') =>
  new AppError(413, message, { code: 'PAYLOAD_TOO_LARGE' });
const tooManyRequests = (message, retryAfterSeconds) =>
  new AppError(429, message, {
    code: 'RATE_LIMITED',
    headers: retryAfterSeconds ? { 'Retry-After': String(retryAfterSeconds) } : undefined,
  });
const serviceUnavailable = (message = 'Servicio no disponible temporalmente') =>
  new AppError(503, message, { code: 'UNAVAILABLE' });

/** Códigos SQLSTATE de PostgreSQL que sabemos traducir. */
const PG_ERRORS = {
  23505: () => conflict('El registro ya existe'),
  23503: () => conflict('La operación entra en conflicto con otros datos relacionados'),
  23514: () => badRequest('Alguno de los valores enviados no está permitido'),
  23502: () => badRequest('Falta un campo obligatorio'),
  '22P02': () => badRequest('Alguno de los datos enviados tiene un formato inválido'),
  22001: () => badRequest('Alguno de los textos enviados es demasiado largo'),
  22007: () => badRequest('Fecha con formato inválido'),
  22008: () => badRequest('Fecha fuera de rango'),
  57014: () => serviceUnavailable('La operación tardó demasiado. Inténtalo de nuevo'),
  53300: () => serviceUnavailable(),
  '57P03': () => serviceUnavailable(),
};

const NETWORK_CODES = new Set([
  'ECONNREFUSED',
  'ECONNRESET',
  'ETIMEDOUT',
  'ENOTFOUND',
  'EAI_AGAIN',
  'EPIPE',
]);

/**
 * Convierte cualquier error en un AppError apto para enviarse al cliente.
 * Los errores no reconocidos se devuelven como 500 genérico (sin detalles).
 * @param {any} err
 * @returns {AppError}
 */
function toAppError(err) {
  if (err instanceof AppError) return err;

  // body-parser / http-errors
  if (err && err.type === 'entity.parse.failed') {
    return badRequest('El cuerpo de la solicitud no es un JSON válido');
  }
  if (err && err.type === 'entity.too.large') {
    return payloadTooLarge();
  }
  if (err && err.type === 'charset.unsupported') {
    return new AppError(415, 'Codificación no soportada', { code: 'UNSUPPORTED_MEDIA_TYPE' });
  }

  // multer
  if (err && err.name === 'MulterError') {
    if (err.code === 'LIMIT_FILE_SIZE') {
      return payloadTooLarge('El archivo supera el tamaño máximo permitido');
    }
    if (err.code === 'LIMIT_UNEXPECTED_FILE') {
      return badRequest("Campo de archivo inesperado. Usa el campo 'archivo'");
    }
    return badRequest('No se pudo procesar el archivo adjunto');
  }

  // PostgreSQL (los errores de pg traen SQLSTATE en err.code)
  if (err && typeof err.code === 'string') {
    const mapper = PG_ERRORS[err.code];
    if (mapper) return mapper();
    if (err.code.startsWith('08') || NETWORK_CODES.has(err.code)) {
      return serviceUnavailable('Base de datos no disponible');
    }
  }

  const cause = err instanceof Error ? err : new Error(String(err));
  return new AppError(500, 'Error interno del servidor', { code: 'INTERNAL', cause });
}

module.exports = {
  AppError,
  badRequest,
  unauthorized,
  forbidden,
  notFound,
  conflict,
  payloadTooLarge,
  tooManyRequests,
  serviceUnavailable,
  toAppError,
};
