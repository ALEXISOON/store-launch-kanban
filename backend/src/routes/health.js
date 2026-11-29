'use strict';

const express = require('express');
const { asyncHandler } = require('../middleware/errorHandler');
const { serviceUnavailable } = require('../errors');

/** Sondas para balanceadores/orquestadores. No requieren autenticación ni exponen datos. */
function healthRouter({ pool }) {
  const router = express.Router();

  // Liveness: el proceso responde.
  router.get('/', (req, res) => {
    res.json({ status: 'ok', uptimeSeconds: Math.round(process.uptime()) });
  });

  // Readiness: además, la base de datos responde.
  router.get(
    '/ready',
    asyncHandler(async (req, res) => {
      try {
        await pool.query('SELECT 1');
      } catch (err) {
        req.log.warn('readiness: base de datos no disponible', { err });
        throw serviceUnavailable('Base de datos no disponible');
      }
      res.json({ status: 'ready' });
    }),
  );

  return router;
}

module.exports = { healthRouter };
