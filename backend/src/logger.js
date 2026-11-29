'use strict';

/**
 * Logger mínimo sin dependencias.
 * - Producción: una línea JSON por evento (apto para Loki/ELK/CloudWatch).
 * - Desarrollo: línea legible.
 * Redacta automáticamente campos sensibles (contraseñas, tokens, cabeceras de autorización).
 */

const LEVELS = { debug: 10, info: 20, warn: 30, error: 40, silent: 100 };
const SENSITIVE_KEY =
  /^(pass(word)?|contrase[ñn]a|authorization|token|jwt|secret|cookie|set-cookie)$/i;
const MAX_DEPTH = 5;

function serializeError(err) {
  const out = { name: err.name, message: err.message };
  if (err.code !== undefined) out.code = err.code;
  if (err.stack) out.stack = err.stack;
  if (err.cause instanceof Error) out.cause = serializeError(err.cause);
  return out;
}

function sanitize(value, depth = 0) {
  if (value instanceof Error) return serializeError(value);
  if (value === null || typeof value !== 'object') return value;
  if (Buffer.isBuffer(value)) return `[Buffer ${value.length} bytes]`;
  if (value instanceof Date) return value.toISOString();
  if (depth >= MAX_DEPTH) return '[Object]';
  if (Array.isArray(value)) return value.map((v) => sanitize(v, depth + 1));
  const out = {};
  for (const [k, v] of Object.entries(value)) {
    out[k] = SENSITIVE_KEY.test(k) ? '[REDACTED]' : sanitize(v, depth + 1);
  }
  return out;
}

/**
 * @param {{level?: string, pretty?: boolean, stream?: {write: (s: string) => void}, bindings?: object, now?: () => Date}} [opts]
 */
function createLogger({
  level = 'info',
  pretty = false,
  stream = process.stdout,
  bindings = {},
  now = () => new Date(),
} = {}) {
  const threshold = LEVELS[level] ?? LEVELS.info;

  function write(lvl, msg, fields) {
    if (LEVELS[lvl] < threshold) return;
    const record = {
      time: now().toISOString(),
      level: lvl,
      msg,
      ...sanitize(bindings),
      ...(fields ? sanitize(fields) : {}),
    };
    if (pretty) {
      const { time, level: l, msg: m, ...rest } = record;
      const extra = Object.keys(rest).length ? ` ${JSON.stringify(rest)}` : '';
      stream.write(`${time} ${l.toUpperCase().padEnd(5)} ${m}${extra}\n`);
    } else {
      stream.write(`${JSON.stringify(record)}\n`);
    }
  }

  return {
    debug: (msg, fields) => write('debug', msg, fields),
    info: (msg, fields) => write('info', msg, fields),
    warn: (msg, fields) => write('warn', msg, fields),
    error: (msg, fields) => write('error', msg, fields),
    child: (extra) =>
      createLogger({ level, pretty, stream, now, bindings: { ...bindings, ...extra } }),
  };
}

module.exports = { createLogger, sanitize };
