'use strict';

const crypto = require('node:crypto');
const express = require('express');

const usuarios = require('../repositories/usuarios');
const { withTransaction } = require('../db/pool');
const { asyncHandler } = require('../middleware/errorHandler');
const { badRequest, conflict, forbidden, notFound, unauthorized } = require('../errors');
const { manageableRoles, canManageRole } = require('../policies');
const { formatUsuario } = require('../formatters');
const { parseLogin, parseRegistro, parseUsuarioUpdate } = require('../validation/schemas');
const { requireUuid } = require('./util');

/**
 * /usuarios
 *  - POST /login            público (con protección contra fuerza bruta)
 *  - GET  /me               cualquier usuario autenticado
 *  - GET  /                 Supervisor (todos) y administradores de departamento (su equipo)
 *  - POST /registro, PUT /:id, DELETE /:id   idem, solo sobre los roles que pueden gestionar
 */
function usuariosRouter({ pool, tokens, passwords, authenticate, loginGuard, config }) {
  const router = express.Router();

  router.post(
    '/login',
    asyncHandler(async (req, res) => {
      const { correo, contrasena } = parseLogin(req.body);
      loginGuard.assertAllowed(req.ip, correo);

      const user = await usuarios.findByEmail(pool, correo);
      const valid = await passwords.verify(contrasena, user ? user.contrasena : null);
      if (!user || !valid) {
        loginGuard.recordFailure(req.ip, correo);
        // Mensaje único: no revela si el correo existe.
        throw unauthorized('Correo o contraseña incorrectos', 'INVALID_CREDENTIALS');
      }
      loginGuard.recordSuccess(req.ip, correo);

      req.log.info('login correcto', { userId: user.id, rol: user.rol });
      res.status(200).json({
        msg: 'Login exitoso',
        usuario: {
          _id: user.id,
          id: user.id,
          nombre: user.nombre,
          apellido: user.apellido,
          rol: user.rol,
          correo: user.correo,
          ciudad: user.ciudad,
          area: user.area,
        },
        token: tokens.sign(user),
        expiresIn: config.auth.jwtExpiresIn,
      });
    }),
  );

  // Todo lo que sigue requiere sesión.
  router.use(authenticate);

  router.get(
    '/me',
    asyncHandler(async (req, res) => {
      const user = await usuarios.findById(pool, req.user.id);
      if (!user) throw unauthorized('La sesión ya no es válida', 'SESSION_INVALID');
      res.json(formatUsuario(user));
    }),
  );

  router.get(
    '/',
    asyncHandler(async (req, res) => {
      const roles = manageableRoles(req.user.rol);
      if (roles.length === 0) throw forbidden();
      const rows =
        req.user.rol === 'Supervisor'
          ? await usuarios.list(pool)
          : await usuarios.list(pool, { roles });
      res.json(rows.map(formatUsuario));
    }),
  );

  router.post(
    '/registro',
    asyncHandler(async (req, res) => {
      const data = parseRegistro(req.body);
      if (!canManageRole(req.user.rol, data.rol)) {
        throw forbidden('No puedes crear usuarios con ese rol');
      }
      if (await usuarios.findByEmail(pool, data.correo)) {
        throw conflict('El correo ya está registrado');
      }
      const id = crypto.randomUUID();
      const contrasenaHash = await passwords.hash(data.contrasena);
      await usuarios.create(pool, { id, ...data, contrasenaHash });
      req.log.info('usuario creado', { targetId: id, rol: data.rol });
      res.status(201).json({ mensaje: 'Usuario creado exitosamente', id, _id: id });
    }),
  );

  router.put(
    '/:id',
    asyncHandler(async (req, res) => {
      const id = requireUuid(req.params.id, 'El id del usuario');
      const patch = parseUsuarioUpdate(req.body);
      const actor = req.user;
      // Se hashea fuera de la transacción: bcrypt es lento y no debe retener bloqueos.
      const contrasenaHash = patch.contrasena ? await passwords.hash(patch.contrasena) : undefined;

      await withTransaction(pool, async (tx) => {
        const supervisors = await usuarios.lockSupervisors(tx);
        const target = await usuarios.findById(tx, id);
        if (!target) throw notFound('Usuario no encontrado');
        if (!canManageRole(actor.rol, target.rol)) {
          throw forbidden('No puedes modificar a este usuario');
        }
        if (patch.rol !== undefined && !canManageRole(actor.rol, patch.rol)) {
          throw forbidden('No puedes asignar ese rol');
        }
        if (id === actor.id && patch.rol !== undefined && patch.rol !== target.rol) {
          throw badRequest('No puedes cambiar tu propio rol');
        }
        if (
          target.rol === 'Supervisor' &&
          patch.rol !== undefined &&
          patch.rol !== 'Supervisor' &&
          supervisors.length <= 1
        ) {
          throw conflict('Debe existir al menos un usuario Supervisor');
        }
        if (patch.correo) {
          const dup = await usuarios.findByEmail(tx, patch.correo);
          if (dup && dup.id !== id) throw conflict('El correo ya está registrado por otro usuario');
        }
        await usuarios.update(tx, id, { ...patch, contrasenaHash });
      });

      req.log.info('usuario actualizado', {
        targetId: id,
        cambioContrasena: Boolean(contrasenaHash),
      });
      res.json({ mensaje: 'Usuario actualizado correctamente' });
    }),
  );

  router.delete(
    '/:id',
    asyncHandler(async (req, res) => {
      const id = requireUuid(req.params.id, 'El id del usuario');
      const actor = req.user;
      if (id === actor.id) throw badRequest('No puedes eliminar tu propio usuario');

      await withTransaction(pool, async (tx) => {
        const supervisors = await usuarios.lockSupervisors(tx);
        const target = await usuarios.findById(tx, id);
        if (!target) throw notFound('Usuario no encontrado');
        if (!canManageRole(actor.rol, target.rol)) {
          throw forbidden('No puedes eliminar a este usuario');
        }
        if (target.rol === 'Supervisor' && supervisors.length <= 1) {
          throw conflict('Debe existir al menos un usuario Supervisor');
        }
        await usuarios.remove(tx, id);
      });

      req.log.info('usuario eliminado', { targetId: id });
      res.json({ mensaje: 'Usuario eliminado correctamente' });
    }),
  );

  return router;
}

module.exports = { usuariosRouter };
