'use strict';

/**
 * Política de contraseñas: longitud antes que complejidad (criterio NIST 800-63B).
 * - Mínimo 8 caracteres.
 * - Máximo 72 BYTES (límite real de bcrypt; más allá se truncaría en silencio).
 * - No puede ser una contraseña trivial muy conocida ni igual al correo.
 */

const MIN_LENGTH = 8;
const MAX_BYTES = 72;

const COMMON = new Set([
  '12345678',
  '123456789',
  '1234567890',
  '87654321',
  'password',
  'password1',
  'password123',
  'contraseña',
  'contrasena',
  'contrasena1',
  'qwertyui',
  'qwerty123',
  'abc12345',
  'iloveyou',
  'admin123',
  'administrador',
  'kanban12345',
  'kanban123456',
  '11111111',
  '00000000',
]);

/**
 * @param {unknown} password
 * @param {{correo?: string}} [ctx]
 * @returns {string|null} Mensaje de error o null si es válida.
 */
function passwordProblem(password, ctx = {}) {
  if (typeof password !== 'string') return 'La contraseña debe ser texto';
  if (password.length < MIN_LENGTH) {
    return `La contraseña debe tener al menos ${MIN_LENGTH} caracteres`;
  }
  if (Buffer.byteLength(password, 'utf8') > MAX_BYTES) {
    return `La contraseña es demasiado larga (máximo ${MAX_BYTES} bytes)`;
  }
  const lower = password.toLowerCase();
  if (COMMON.has(lower)) return 'La contraseña es demasiado común; elige una más segura';
  if (/^(.)\1+$/.test(password)) return 'La contraseña no puede repetir un solo carácter';
  if (ctx.correo && lower === String(ctx.correo).toLowerCase()) {
    return 'La contraseña no puede ser igual al correo';
  }
  return null;
}

module.exports = { passwordProblem, MIN_LENGTH, MAX_BYTES };
