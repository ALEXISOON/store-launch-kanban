'use strict';

const { unauthorized, forbidden } = require('../errors');
const { isAllowed } = require('../policies');

/**
 * Middleware de autenticación.
 * - Exige `Authorization: Bearer <jwt>` válido.
 * - Recarga al usuario desde la BD en cada petición: un usuario eliminado pierde acceso al instante
 *   y un cambio de rol surte efecto sin esperar a que caduque el token.
 * - Invalida tokens emitidos antes del último cambio de contraseña.
 *
 * @param {{tokens: {verify: (t: string) => {sub: string, iat?: number}}, findUserById: (id: string) => Promise<any>}} deps
 */
function createAuthenticate({ tokens, findUserById }) {
  return async function authenticate(req, res, next) {
    try {
      const header = req.get('Authorization') || '';
      const match = /^Bearer\s+(\S+)$/i.exec(header);
      if (!match) throw unauthorized('Se requiere autenticación');

      const payload = tokens.verify(match[1]); // lanza AppError 401 si es inválido o expiró
      const user = await findUserById(payload.sub);
      if (!user) throw unauthorized('La sesión ya no es válida', 'SESSION_INVALID');

      if (user.password_changed_at && typeof payload.iat === 'number') {
        const changedSeconds = Math.floor(new Date(user.password_changed_at).getTime() / 1000);
        if (payload.iat < changedSeconds) {
          throw unauthorized(
            'La sesión ya no es válida. Inicia sesión nuevamente',
            'SESSION_INVALID',
          );
        }
      }

      req.user = {
        id: user.id,
        rol: user.rol,
        correo: user.correo,
        nombre: user.nombre,
        apellido: user.apellido,
      };
      return next();
    } catch (err) {
      return next(err);
    }
  };
}

/**
 * Autoriza por regla de `policies` (lista de roles o ANY). Debe ir después de `authenticate`.
 * @param {string[]|string} rule
 */
function authorize(rule) {
  return (req, res, next) => {
    if (!req.user) return next(unauthorized('Se requiere autenticación'));
    if (!isAllowed(rule, req.user.rol)) return next(forbidden());
    return next();
  };
}

module.exports = { createAuthenticate, authorize };
