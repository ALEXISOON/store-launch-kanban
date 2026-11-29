'use strict';

const express = require('express');
const cors = require('cors');

const { requestContext } = require('./middleware/requestContext');
const { securityHeaders } = require('./middleware/securityHeaders');
const { createRateLimiter, LoginGuard } = require('./middleware/rateLimit');
const { createAuthenticate } = require('./middleware/auth');
const { createUpload } = require('./middleware/upload');
const { notFoundHandler, errorHandler } = require('./middleware/errorHandler');
const { createTokenService } = require('./services/tokens');
const { createPasswordService } = require('./services/passwords');
const usuarios = require('./repositories/usuarios');
const { isUuid } = require('./validation/primitives');
const { healthRouter } = require('./routes/health');
const { usuariosRouter } = require('./routes/usuarios');
const { solicitudesRouter } = require('./routes/solicitudes');
const { procesosRouter } = require('./routes/procesos');

/** Opciones CORS: en producción solo los orígenes listados; apps móviles/escritorio no envían Origin. */
function corsOptions(config) {
  const allowed = config.cors.origins;
  const allowAny = allowed.includes('*');
  return {
    origin(origin, callback) {
      if (!origin || allowAny || allowed.includes(origin)) return callback(null, true);
      return callback(null, false);
    },
    methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
    allowedHeaders: ['Content-Type', 'Authorization', 'X-Request-Id'],
    exposedHeaders: ['Content-Disposition', 'X-Request-Id', 'Retry-After'],
    maxAge: 600,
  };
}

/**
 * Construye la aplicación Express. No abre puertos ni toca el proceso: se puede instanciar en tests.
 * @param {{config: object, logger: object, pool: object}} deps
 */
function createApp({ config, logger, pool }) {
  const app = express();
  app.disable('x-powered-by');
  app.set('trust proxy', config.server.trustProxy);

  const tokens = createTokenService({
    secret: config.auth.jwtSecret,
    issuer: config.auth.jwtIssuer,
    expiresIn: config.auth.jwtExpiresIn,
  });
  const passwords = createPasswordService({ rounds: config.auth.bcryptRounds });
  const authenticate = createAuthenticate({
    tokens,
    findUserById: (id) => (isUuid(id) ? usuarios.findById(pool, id) : Promise.resolve(null)),
  });
  const loginGuard = new LoginGuard({
    windowMs: config.rateLimit.loginWindowMs,
    maxFailures: config.rateLimit.loginMaxFailures,
    maxIpFailures: config.rateLimit.loginIpMaxFailures,
  });
  const globalLimiter = createRateLimiter({
    windowMs: config.rateLimit.globalWindowMs,
    max: config.rateLimit.globalMax,
    skip: (req) => req.method === 'OPTIONS' || req.path.startsWith('/health'),
  });
  const upload = createUpload({ maxBytes: config.uploads.maxBytes });

  app.use(requestContext({ logger }));
  app.use(securityHeaders({ hsts: config.isProduction }));
  app.use(cors(corsOptions(config)));
  app.use(globalLimiter);
  // JSON pequeño: los archivos viajan por multipart (con su propio límite).
  app.use(express.json({ limit: '1mb' }));

  app.use('/health', healthRouter({ pool }));
  app.use(
    '/usuarios',
    usuariosRouter({ pool, tokens, passwords, authenticate, loginGuard, config }),
  );
  app.use('/solicitudes', solicitudesRouter({ pool, authenticate, upload }));
  app.use('/procesos', procesosRouter({ pool, authenticate }));

  app.use(notFoundHandler);
  app.use(errorHandler({ logger }));

  // Para que el servidor pueda liberar los temporizadores al cerrar.
  app.locals.close = () => {
    globalLimiter.close();
    loginGuard.close();
  };
  app.locals.services = { tokens, passwords };
  return app;
}

module.exports = { createApp, corsOptions };
