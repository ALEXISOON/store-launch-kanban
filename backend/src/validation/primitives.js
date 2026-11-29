'use strict';

const { badRequest } = require('../errors');

/**
 * Utilidades de validación sin dependencias. Cada `parseXxx` acumula errores por campo
 * y lanza un único AppError 400 cuyo mensaje es legible para el usuario final.
 */

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

const isUuid = (v) => typeof v === 'string' && UUID_RE.test(v);
const isPlainObject = (v) => v !== null && typeof v === 'object' && !Array.isArray(v);

class Collector {
  constructor(body) {
    this.body = isPlainObject(body) ? body : {};
    this.errors = {};
    this.invalidBody = !isPlainObject(body);
  }

  fail(field, message) {
    if (!this.errors[field]) this.errors[field] = message;
  }

  has(field) {
    return this.body[field] !== undefined;
  }

  /** Texto. `required` => no vacío. Devuelve el valor recortado o undefined si no se envió. */
  string(field, label, { required = false, max = 255, allowEmpty = false } = {}) {
    const raw = this.body[field];
    if (raw === undefined || raw === null) {
      if (required) this.fail(field, `${label} es obligatorio`);
      return undefined;
    }
    if (typeof raw !== 'string') {
      this.fail(field, `${label} debe ser texto`);
      return undefined;
    }
    const value = raw.trim();
    if (value === '' && !allowEmpty) {
      if (required) this.fail(field, `${label} es obligatorio`);
      return undefined;
    }
    if (value.length > max) {
      this.fail(field, `${label} no puede superar ${max} caracteres`);
      return undefined;
    }
    return value;
  }

  oneOf(field, label, allowed, { required = false, normalize = (v) => v } = {}) {
    const value = this.string(field, label, { required, max: 100 });
    if (value === undefined) return undefined;
    const normalized = normalize(value);
    if (!allowed.includes(normalized)) {
      this.fail(field, `${label} no es válido. Valores permitidos: ${allowed.join(', ')}`);
      return undefined;
    }
    return normalized;
  }

  email(field, label, { required = false } = {}) {
    const value = this.string(field, label, { required, max: 150 });
    if (value === undefined) return undefined;
    if (!EMAIL_RE.test(value)) {
      this.fail(field, `${label} no es un correo válido`);
      return undefined;
    }
    return value.toLowerCase();
  }

  uuid(field, label, { required = false } = {}) {
    const value = this.string(field, label, { required, max: 64 });
    if (value === undefined) return undefined;
    if (!isUuid(value)) {
      this.fail(field, `${label} no es un identificador válido`);
      return undefined;
    }
    return value;
  }

  /**
   * Fecha. Devuelve: Date | null (si se envió null/'' y `nullable`) | undefined (no enviado).
   */
  date(field, label, { required = false, nullable = false } = {}) {
    const raw = this.body[field];
    if (raw === undefined) {
      if (required) this.fail(field, `${label} es obligatoria`);
      return undefined;
    }
    if (raw === null || raw === '') {
      if (nullable) return null;
      this.fail(field, `${label} es obligatoria`);
      return undefined;
    }
    if (typeof raw !== 'string' && typeof raw !== 'number') {
      this.fail(field, `${label} no es una fecha válida`);
      return undefined;
    }
    const d = new Date(raw);
    if (Number.isNaN(d.getTime())) {
      this.fail(field, `${label} no es una fecha válida`);
      return undefined;
    }
    return d;
  }

  integer(field, label, { min = 0, max = 1000000 } = {}) {
    const raw = this.body[field];
    if (raw === undefined || raw === null) return undefined;
    const n = typeof raw === 'string' && raw.trim() !== '' ? Number(raw) : raw;
    if (!Number.isInteger(n) || n < min || n > max) {
      this.fail(field, `${label} debe ser un entero entre ${min} y ${max}`);
      return undefined;
    }
    return n;
  }

  /** Lanza AppError 400 si hubo errores. */
  done() {
    const messages = Object.values(this.errors);
    if (this.invalidBody) {
      throw badRequest('El cuerpo de la solicitud debe ser un objeto JSON');
    }
    if (messages.length > 0) {
      throw badRequest(messages.join('. '), this.errors);
    }
  }
}

/** Quita claves con valor undefined para poder iterar solo lo enviado. */
function defined(obj) {
  return Object.fromEntries(Object.entries(obj).filter(([, v]) => v !== undefined));
}

module.exports = { Collector, defined, isUuid, isPlainObject, UUID_RE, EMAIL_RE };
