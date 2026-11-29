'use strict';

/**
 * Cabeceras de seguridad para una API JSON (equivalente reducido a helmet, sin dependencias).
 * @param {{hsts?: boolean}} [opts] hsts: enviar Strict-Transport-Security (solo si se sirve por HTTPS).
 */
function securityHeaders({ hsts = false } = {}) {
  return (req, res, next) => {
    res.set({
      'X-Content-Type-Options': 'nosniff',
      'X-Frame-Options': 'DENY',
      'Referrer-Policy': 'no-referrer',
      'Content-Security-Policy': "default-src 'none'; frame-ancestors 'none'",
      'Cross-Origin-Opener-Policy': 'same-origin',
      // Las respuestas contienen datos de usuario: que ningún proxy/navegador las cachee.
      'Cache-Control': 'no-store',
      Pragma: 'no-cache',
    });
    if (hsts) {
      res.set('Strict-Transport-Security', 'max-age=15552000; includeSubDomains');
    }
    next();
  };
}

module.exports = { securityHeaders };
