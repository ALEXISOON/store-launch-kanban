'use strict';

const jwt = require('jsonwebtoken');
const { unauthorized } = require('../errors');

const ALGORITHM = 'HS256';

/**
 * Emisión y verificación de JWT. El algoritmo está fijado (no se acepta el que diga el token).
 * @param {{secret: string, issuer: string, expiresIn: string}} opts
 */
function createTokenService({ secret, issuer, expiresIn }) {
  return {
    sign(user) {
      return jwt.sign({ rol: user.rol }, secret, {
        algorithm: ALGORITHM,
        subject: user.id,
        issuer,
        expiresIn,
      });
    },

    /** @returns {{sub: string, rol: string, iat: number, exp: number}} */
    verify(token) {
      try {
        return jwt.verify(token, secret, { algorithms: [ALGORITHM], issuer });
      } catch (err) {
        if (err && err.name === 'TokenExpiredError') {
          throw unauthorized('La sesión expiró. Inicia sesión nuevamente', 'TOKEN_EXPIRED');
        }
        throw unauthorized('Token inválido', 'TOKEN_INVALID');
      }
    },
  };
}

module.exports = { createTokenService };
