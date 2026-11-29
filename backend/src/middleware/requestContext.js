'use strict';

const crypto = require('node:crypto');

const INCOMING_ID_RE = /^[A-Za-z0-9._-]{8,64}$/;

/**
 * Asigna un id de petición (visible en la cabecera X-Request-Id y en los logs),
 * crea `req.log` y registra una línea de acceso al terminar la respuesta.
 */
function requestContext({ logger, quietPaths = ['/health', '/health/ready'] }) {
  return (req, res, next) => {
    const incoming = req.get('X-Request-Id');
    req.id = incoming && INCOMING_ID_RE.test(incoming) ? incoming : crypto.randomUUID();
    req.log = logger.child({ requestId: req.id });
    res.set('X-Request-Id', req.id);

    const started = process.hrtime.bigint();
    res.on('finish', () => {
      const durationMs = Number(process.hrtime.bigint() - started) / 1e6;
      const path = req.originalUrl.split('?')[0]; // nunca registrar query strings
      const fields = {
        method: req.method,
        path,
        status: res.statusCode,
        durationMs: Math.round(durationMs * 10) / 10,
        ip: req.ip,
        ...(req.user ? { userId: req.user.id, rol: req.user.rol } : {}),
      };
      const quiet = quietPaths.includes(path);
      if (res.statusCode >= 500) req.log.error('request', fields);
      else if (quiet) req.log.debug('request', fields);
      else req.log.info('request', fields);
    });
    next();
  };
}

module.exports = { requestContext };
