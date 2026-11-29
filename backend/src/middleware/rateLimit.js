'use strict';

const { tooManyRequests } = require('../errors');

/**
 * Limitadores en memoria (ventana fija). Suficientes para una sola instancia; si se escala a
 * varias réplicas, sustituir por un almacén compartido (Redis) o limitar en el proxy inverso.
 */

class WindowCounter {
  constructor({ windowMs, now = Date.now, maxKeys = 50000 }) {
    this.windowMs = windowMs;
    this.now = now;
    this.maxKeys = maxKeys;
    /** @type {Map<string, {count: number, resetAt: number}>} */
    this.entries = new Map();
    this.timer = setInterval(() => this.sweep(), Math.max(windowMs, 1000));
    if (typeof this.timer.unref === 'function') this.timer.unref();
  }

  sweep() {
    const t = this.now();
    for (const [key, entry] of this.entries) {
      if (entry.resetAt <= t) this.entries.delete(key);
    }
    // Defensa ante crecimiento descontrolado: descarta las entradas más antiguas.
    while (this.entries.size > this.maxKeys) {
      const oldest = this.entries.keys().next().value;
      this.entries.delete(oldest);
    }
  }

  /** Devuelve la entrada vigente (sin incrementar). */
  peek(key) {
    const entry = this.entries.get(key);
    if (!entry || entry.resetAt <= this.now()) return null;
    return entry;
  }

  /** Incrementa y devuelve la entrada vigente. */
  hit(key) {
    let entry = this.peek(key);
    if (!entry) {
      entry = { count: 0, resetAt: this.now() + this.windowMs };
      this.entries.set(key, entry);
      if (this.entries.size > this.maxKeys) this.sweep();
    }
    entry.count += 1;
    return entry;
  }

  reset(key) {
    this.entries.delete(key);
  }

  close() {
    clearInterval(this.timer);
  }
}

/**
 * Limitador general por IP (middleware Express).
 * @param {{windowMs: number, max: number, now?: () => number, skip?: (req: any) => boolean}} opts
 */
function createRateLimiter({ windowMs, max, now = Date.now, skip = () => false }) {
  const counter = new WindowCounter({ windowMs, now });

  const middleware = (req, res, next) => {
    if (skip(req)) return next();
    const entry = counter.hit(req.ip || 'unknown');
    const remaining = Math.max(0, max - entry.count);
    const resetSeconds = Math.max(1, Math.ceil((entry.resetAt - now()) / 1000));
    res.set('RateLimit-Limit', String(max));
    res.set('RateLimit-Remaining', String(remaining));
    res.set('RateLimit-Reset', String(resetSeconds));
    if (entry.count > max) {
      return next(
        tooManyRequests('Demasiadas solicitudes. Inténtalo de nuevo en unos minutos', resetSeconds),
      );
    }
    return next();
  };
  middleware.close = () => counter.close();
  return middleware;
}

/**
 * Protección contra fuerza bruta en el login: cuenta SOLO los intentos fallidos,
 * por (IP + correo) y por IP. Un login correcto limpia el contador de (IP + correo).
 */
class LoginGuard {
  constructor({ windowMs, maxFailures, maxIpFailures, now = Date.now }) {
    this.byAccount = new WindowCounter({ windowMs, now });
    this.byIp = new WindowCounter({ windowMs, now });
    this.maxFailures = maxFailures;
    this.maxIpFailures = maxIpFailures;
    this.now = now;
  }

  static accountKey(ip, correo) {
    return `${ip}|${String(correo).toLowerCase()}`;
  }

  /** Lanza 429 si el origen está bloqueado temporalmente. */
  assertAllowed(ip, correo) {
    const account = this.byAccount.peek(LoginGuard.accountKey(ip, correo));
    const ipEntry = this.byIp.peek(ip);
    const blocked =
      (account && account.count >= this.maxFailures) ||
      (ipEntry && ipEntry.count >= this.maxIpFailures);
    if (blocked) {
      const resetAt = Math.max(account ? account.resetAt : 0, ipEntry ? ipEntry.resetAt : 0);
      const seconds = Math.max(1, Math.ceil((resetAt - this.now()) / 1000));
      throw tooManyRequests('Demasiados intentos fallidos. Inténtalo de nuevo más tarde', seconds);
    }
  }

  recordFailure(ip, correo) {
    this.byAccount.hit(LoginGuard.accountKey(ip, correo));
    this.byIp.hit(ip);
  }

  recordSuccess(ip, correo) {
    this.byAccount.reset(LoginGuard.accountKey(ip, correo));
  }

  close() {
    this.byAccount.close();
    this.byIp.close();
  }
}

module.exports = { createRateLimiter, LoginGuard, WindowCounter };
