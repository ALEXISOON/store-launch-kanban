'use strict';

const { badRequest } = require('../errors');
const { isUuid } = require('../validation/primitives');

/** Valida un identificador UUID recibido en la ruta. */
function requireUuid(value, label = 'El identificador') {
  if (!isUuid(value)) throw badRequest(`${label} no es válido`);
  return value;
}

module.exports = { requireUuid };
