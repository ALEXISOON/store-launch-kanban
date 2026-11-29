'use strict';

/**
 * Pruebas de integración: API real (Express + pg) contra un PostgreSQL de pruebas.
 *
 *   TEST_DATABASE_URL=postgresql://postgres:postgres@localhost:5432/kanban_launch_test npm run test:integration
 *
 * Usa una base de datos DEDICADA a pruebas (se aplican las migraciones y se crean datos con prefijo
 * único; al terminar se limpian). Si TEST_DATABASE_URL no está definida, las pruebas se omiten.
 */

const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const path = require('node:path');

const DATABASE_URL = process.env.TEST_DATABASE_URL;
const skip = DATABASE_URL
  ? false
  : 'define TEST_DATABASE_URL para ejecutar las pruebas de integración';

const PASSWORD = 'Clave-de-pruebas-9';
const PDF = Buffer.concat([Buffer.from('%PDF-1.7\n'), Buffer.alloc(64, 0x20)]);

test('API Store Launch Kanban (integración)', { skip }, async (t) => {
  // Las dependencias se cargan aquí para que la suite se pueda omitir sin tenerlas instaladas.
  const { loadConfig } = require('../../src/config');
  const { createLogger } = require('../../src/logger');
  const { createPool } = require('../../src/db/pool');
  const { runMigrations } = require('../../src/db/migrate');
  const { createApp } = require('../../src/app');
  const { createPasswordService } = require('../../src/services/passwords');
  const usuarios = require('../../src/repositories/usuarios');

  const run = crypto.randomBytes(4).toString('hex');
  const config = loadConfig({
    NODE_ENV: 'test',
    DATABASE_URL,
    JWT_SECRET: crypto.randomBytes(32).toString('hex'),
    BCRYPT_ROUNDS: '10',
    LOGIN_MAX_FAILURES: '5',
  });
  const logger = createLogger({ level: 'silent' });
  const pool = createPool(config, logger);
  await runMigrations(pool, path.join(__dirname, '..', '..', 'migrations'), logger);
  const passwords = createPasswordService({ rounds: 10 });
  const hash = await passwords.hash(PASSWORD);

  const app = createApp({ config, logger, pool });
  const server = await new Promise((resolve) => {
    const s = app.listen(0, '127.0.0.1', () => resolve(s));
  });
  const base = `http://127.0.0.1:${server.address().port}`;

  const emails = [];
  const mkUser = async (rol) => {
    const correo = `${rol.toLowerCase().replace(/[^a-z]/g, '')}.${run}@qa.kanban.test`;
    emails.push(correo);
    const u = await usuarios.create(pool, {
      id: crypto.randomUUID(),
      nombre: 'Test',
      apellido: rol,
      correo,
      contrasenaHash: hash,
      rol,
      ciudad: 'Quito',
      area: 'TI',
    });
    return { ...u, correo };
  };

  async function api(method, url, { token, json, form } = {}) {
    const headers = {};
    if (token) headers.Authorization = `Bearer ${token}`;
    let body;
    if (json !== undefined) {
      headers['Content-Type'] = 'application/json';
      body = JSON.stringify(json);
    } else if (form) body = form;
    const res = await fetch(base + url, { method, headers, body });
    const text = await res.text();
    let data;
    try {
      data = JSON.parse(text);
    } catch {
      data = text;
    }
    return { status: res.status, data, headers: res.headers, raw: text };
  }
  const login = async (correo, contraseña = PASSWORD) =>
    api('POST', '/usuarios/login', { json: { correo, contraseña } });

  const sup = await mkUser('Supervisor');
  const sdAdmin = await mkUser('SD');
  const sdUser = await mkUser('SD_USER');
  const ar = await mkUser('A.R');
  const cont = await mkUser('Cont');
  const tokens = {};
  for (const u of [sup, sdAdmin, sdUser, ar, cont]) {
    const r = await login(u.correo);
    assert.equal(r.status, 200, `login de ${u.rol}`);
    tokens[u.rol] = r.data.token;
  }

  t.after(async () => {
    server.close();
    app.locals.close();
    await pool.query('DELETE FROM solicitudes WHERE nombre_tienda LIKE $1', [`IT-${run}%`]);
    await pool.query('DELETE FROM procesos WHERE nombre_proceso LIKE $1', [`IT-${run}%`]);
    await pool.query('DELETE FROM usuarios WHERE correo = ANY($1::text[]) OR correo LIKE $2', [
      emails,
      `%.${run}@qa.kanban.test`,
    ]);
    await pool.end();
  });

  await t.test('health y rutas inexistentes', async () => {
    assert.equal((await api('GET', '/health')).status, 200);
    assert.equal((await api('GET', '/health/ready')).status, 200);
    const nf = await api('GET', '/no-existe');
    assert.equal(nf.status, 404);
    assert.ok(nf.data.requestId);
    assert.equal(nf.headers.get('x-content-type-options'), 'nosniff');
    assert.equal(nf.headers.get('x-powered-by'), null);
  });

  await t.test('todas las rutas de datos exigen autenticación', async () => {
    for (const [m, u] of [
      ['GET', '/usuarios'],
      ['GET', '/procesos'],
      ['GET', '/solicitudes'],
      ['DELETE', `/usuarios/${crypto.randomUUID()}`],
      ['POST', '/procesos'],
    ]) {
      assert.equal((await api(m, u)).status, 401, `${m} ${u}`);
    }
    assert.equal((await api('GET', '/procesos', { token: 'basura' })).status, 401);
  });

  await t.test('login: mensaje único para correo inexistente y contraseña errónea', async () => {
    const a = await login(`noexiste.${run}@qa.kanban.test`, 'loquesea123');
    const b = await login(sup.correo, 'otra-clave-123');
    assert.equal(a.status, 401);
    assert.equal(b.status, 401);
    assert.equal(a.data.error, b.data.error);
  });

  await t.test('login: bloqueo tras demasiados intentos fallidos', async () => {
    const victim = await mkUser('Op');
    let last;
    for (let i = 0; i < 6; i += 1) last = await login(victim.correo, 'incorrecta-123');
    assert.equal(last.status, 429);
    assert.ok(last.headers.get('retry-after'));
  });

  await t.test('login correcto devuelve token y usuario sin contraseña', async () => {
    const r = await login(sup.correo.toUpperCase());
    assert.equal(r.status, 200);
    assert.equal(r.data.usuario.rol, 'Supervisor');
    assert.ok(!r.raw.includes('contrasena'));
    const me = await api('GET', '/usuarios/me', { token: r.data.token });
    assert.equal(me.status, 200);
    assert.equal(me.data.correo, sup.correo);
  });

  await t.test('gestión de usuarios respeta los roles', async () => {
    // SD_USER no puede ni listar ni crear.
    assert.equal((await api('GET', '/usuarios', { token: tokens.SD_USER })).status, 403);

    const body = (rol, correo) => ({
      nombre: 'N',
      apellido: 'A',
      correo,
      contraseña: PASSWORD,
      rol,
      ciudad: 'Quito',
      area: 'TI',
    });
    // El admin SD solo crea SD_USER.
    const okCorreo = `nuevo.${run}@qa.kanban.test`;
    emails.push(okCorreo);
    const created = await api('POST', '/usuarios/registro', {
      token: tokens.SD,
      json: body('SD_USER', okCorreo),
    });
    assert.equal(created.status, 201);
    assert.equal(
      (
        await api('POST', '/usuarios/registro', {
          token: tokens.SD,
          json: body('Supervisor', `x1.${run}@qa.kanban.test`),
        })
      ).status,
      403,
    );
    assert.equal(
      (
        await api('POST', '/usuarios/registro', {
          token: tokens.SD,
          json: body('CX_USER', `x2.${run}@qa.kanban.test`),
        })
      ).status,
      403,
    );
    // Duplicado (sin distinguir mayúsculas) y contraseña débil.
    assert.equal(
      (
        await api('POST', '/usuarios/registro', {
          token: tokens.SD,
          json: body('SD_USER', okCorreo.toUpperCase()),
        })
      ).status,
      409,
    );
    const weak = await api('POST', '/usuarios/registro', {
      token: tokens.SD,
      json: { ...body('SD_USER', `x3.${run}@qa.kanban.test`), contraseña: '123456' },
    });
    assert.equal(weak.status, 400);
    assert.match(weak.data.error, /8 caracteres/);

    // El admin SD ve solo su equipo; el Supervisor ve todo y nunca recibe hashes.
    const team = await api('GET', '/usuarios', { token: tokens.SD });
    assert.ok(team.data.length >= 1 && team.data.every((u) => u.rol === 'SD_USER'));
    const all = await api('GET', '/usuarios', { token: tokens.Supervisor });
    assert.ok(all.data.some((u) => u.rol === 'Supervisor'));
    assert.ok(!all.raw.includes('contrasena'));

    // Un admin no puede modificar a un Supervisor ni escalar roles; un Supervisor no se elimina a sí mismo.
    assert.equal(
      (await api('PUT', `/usuarios/${sup.id}`, { token: tokens.SD, json: { nombre: 'Hack' } }))
        .status,
      403,
    );
    assert.equal(
      (await api('DELETE', `/usuarios/${sup.id}`, { token: tokens.Supervisor })).status,
      400,
    );
    assert.equal(
      (
        await api('PUT', `/usuarios/${created.data.id}`, {
          token: tokens.SD,
          json: { rol: 'Supervisor' },
        })
      ).status,
      403,
    );

    // Cambiar la contraseña invalida los tokens anteriores del usuario afectado.
    const victim = await login(okCorreo);
    assert.equal(victim.status, 200);
    await new Promise((r) => setTimeout(r, 1100)); // el `iat` del JWT tiene resolución de segundos
    const upd = await api('PUT', `/usuarios/${created.data.id}`, {
      token: tokens.SD,
      json: { contraseña: 'Nueva-clave-segura-1' },
    });
    assert.equal(upd.status, 200);
    assert.equal((await api('GET', '/usuarios/me', { token: victim.data.token })).status, 401);
    assert.equal((await login(okCorreo, 'Nueva-clave-segura-1')).status, 200);

    // Eliminar: su equipo sí; luego su token deja de valer.
    assert.equal(
      (await api('DELETE', `/usuarios/${created.data.id}`, { token: tokens.SD })).status,
      200,
    );
    assert.equal((await api('GET', '/usuarios/me', { token: victim.data.token })).status, 401);
  });

  await t.test('procesos, listas y tarjetas', async () => {
    const T = tokens.SD_USER; // cualquier rol autenticado opera procesos (ver policies.js)
    const name = `IT-${run} Tienda/Ñandú`;
    const enc = encodeURIComponent(name);

    const bad = await api('POST', '/procesos', {
      token: T,
      json: { nombre: name, fechaInicio: 'ayer', fechaFin: 'mañana' },
    });
    assert.equal(bad.status, 400);

    const mk = () =>
      api('POST', '/procesos', {
        token: T,
        json: {
          nombre: name,
          fechaInicio: '2026-01-01T00:00:00Z',
          fechaFin: '2026-03-01T00:00:00Z',
          estado: 'echo',
        },
      });
    const created = await mk();
    assert.equal(created.status, 201);
    assert.equal(created.data.proceso.estado, 'hecho'); // alias heredado normalizado
    const dup = await mk();
    assert.equal(dup.status, 409);
    assert.equal(dup.data.nombreColeccion, name); // la app depende de este campo

    assert.equal((await api('GET', `/procesos/${enc}`, { token: T })).status, 200);
    assert.equal((await api('GET', '/procesos/no-existe-' + run, { token: T })).status, 404);

    const lista = await api('POST', `/procesos/${enc}/lists`, {
      token: T,
      json: { titulo: 'Planeación' },
    });
    assert.equal(lista.status, 201);
    const otro = `IT-${run} Otro`;
    await api('POST', '/procesos', {
      token: T,
      json: { nombre: otro, fechaInicio: '2026-01-01', fechaFin: '2026-02-01' },
    });
    const listaOtro = await api('POST', `/procesos/${encodeURIComponent(otro)}/lists`, {
      token: T,
      json: { titulo: 'X' },
    });

    // La tarjeta no puede apuntar a una lista de otro proceso.
    const cross = await api('POST', `/procesos/${enc}/cards`, {
      token: T,
      json: { titulo: 'Tarea', idLista: listaOtro.data._id },
    });
    assert.equal(cross.status, 400);

    const card = await api('POST', `/procesos/${enc}/cards`, {
      token: T,
      json: { titulo: 'Tarea', idLista: lista.data._id, fechaVencimiento: '2026-02-01T00:00:00Z' },
    });
    assert.equal(card.status, 201);
    assert.equal(card.data.estado, 'pendiente');

    // Marcar como hecho fija fechaCompletado; volver a pendiente la limpia.
    const done = await api('PUT', `/procesos/${enc}/cards/${card.data._id}`, {
      token: T,
      json: { estado: 'hecho' },
    });
    assert.equal(done.status, 200);
    assert.ok(done.data.fechaCompletado);
    const back = await api('PUT', `/procesos/${enc}/cards/${card.data._id}`, {
      token: T,
      json: { estado: 'pendiente' },
    });
    assert.equal(back.data.fechaCompletado, null);
    assert.equal(
      (
        await api('PUT', `/procesos/${enc}/cards/${card.data._id}`, {
          token: T,
          json: { estado: 'terminadísimo' },
        })
      ).status,
      400,
    );

    // No se puede operar una tarjeta a través de otro proceso.
    assert.equal(
      (
        await api('DELETE', `/procesos/${encodeURIComponent(otro)}/cards/${card.data._id}`, {
          token: T,
        })
      ).status,
      404,
    );
    assert.equal((await api('GET', `/procesos/${enc}/cards/${'x'}`, { token: T })).status, 404);

    // Renombrar propaga a listas y tarjetas.
    const newName = `IT-${run} Renombrado`;
    assert.equal(
      (await api('PUT', `/procesos/${enc}`, { token: T, json: { nombre: newName } })).status,
      200,
    );
    const cards = await api('GET', `/procesos/${encodeURIComponent(newName)}/cards`, { token: T });
    assert.equal(cards.data.length, 1);

    // Borrar el proceso elimina todo.
    assert.equal(
      (await api('DELETE', `/procesos/${encodeURIComponent(newName)}`, { token: T })).status,
      200,
    );
    assert.deepEqual(
      (await api('GET', `/procesos/${encodeURIComponent(newName)}/cards`, { token: T })).data,
      [],
    );
    await api('DELETE', `/procesos/${encodeURIComponent(otro)}`, { token: T });
  });

  await t.test('solicitudes: roles, validación de archivo y trazabilidad', async () => {
    const form = (
      extra = {},
      file = { buf: PDF, name: 'plano ñ.pdf', type: 'application/pdf' },
    ) => {
      const f = new FormData();
      f.set('nombreTienda', `IT-${run} Sucursal`);
      f.set('direccion', 'Av. Siempre Viva 123');
      f.set('justificacion', 'Zona de alto tráfico');
      for (const [k, v] of Object.entries(extra)) f.set(k, v);
      if (file) f.set('archivo', new Blob([file.buf], { type: file.type }), file.name);
      return f;
    };

    // Solo A.R (y Supervisor) crean; Cont no.
    assert.equal(
      (await api('POST', '/solicitudes', { token: tokens.Cont, form: form() })).status,
      403,
    );
    // Intento de auto-aprobación: el estado enviado se ignora.
    const created = await api('POST', '/solicitudes', {
      token: tokens['A.R'],
      form: form({ estado: 'aprobada' }),
    });
    assert.equal(created.status, 201);
    assert.equal(created.data.estado, 'pendiente');
    assert.equal(created.data.archivo.nombreOriginal, 'plano ñ.pdf');
    const id = created.data._id;

    // Archivos no permitidos o con contenido falso.
    const exe = await api('POST', '/solicitudes', {
      token: tokens['A.R'],
      form: form({}, { buf: PDF, name: 'virus.exe', type: 'application/octet-stream' }),
    });
    assert.equal(exe.status, 400);
    const fake = await api('POST', '/solicitudes', {
      token: tokens['A.R'],
      form: form(
        {},
        {
          buf: Buffer.from('<html><script>alert(1)</script></html>'),
          name: 'falso.pdf',
          type: 'application/pdf',
        },
      ),
    });
    assert.equal(fake.status, 400);

    // Lectura/revisión por rol.
    assert.equal((await api('GET', '/solicitudes', { token: tokens.SD_USER })).status, 403);
    assert.equal(
      (
        await api('PATCH', `/solicitudes/${id}`, {
          token: tokens['A.R'],
          json: { estado: 'aprobada' },
        })
      ).status,
      403,
    );
    assert.equal(
      (
        await api('PATCH', `/solicitudes/${id}`, {
          token: tokens.Cont,
          json: { estado: 'inventado' },
        })
      ).status,
      400,
    );
    const rev = await api('PATCH', `/solicitudes/${id}`, {
      token: tokens.Cont,
      json: { estado: 'aprobada' },
    });
    assert.equal(rev.status, 200);
    assert.equal(rev.data.estado, 'aprobada');
    assert.equal(rev.data.revisadoPor, cont.id);
    assert.equal(rev.data.creadoPor, ar.id);

    // Descarga: mismo contenido, cabeceras seguras.
    const dl = await fetch(`${base}/solicitudes/${id}/archivo`, {
      headers: { Authorization: `Bearer ${tokens.Cont}` },
    });
    assert.equal(dl.status, 200);
    assert.equal(dl.headers.get('content-type'), 'application/pdf');
    assert.match(dl.headers.get('content-disposition'), /^attachment/);
    assert.deepEqual(Buffer.from(await dl.arrayBuffer()), PDF);
    assert.equal((await api('GET', `/solicitudes/${id}/archivo`)).status, 401);

    assert.equal((await api('GET', '/solicitudes/no-es-uuid', { token: tokens.Cont })).status, 400);
    assert.equal((await api('DELETE', `/solicitudes/${id}`, { token: tokens.Cont })).status, 200);
    assert.equal((await api('GET', `/solicitudes/${id}`, { token: tokens.Cont })).status, 404);
  });

  await t.test(
    'entradas anómalas: JSON roto y cuerpo gigante no tumban ni filtran nada',
    async () => {
      const broken = await fetch(`${base}/usuarios/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: '{"correo": ',
      });
      assert.equal(broken.status, 400);
      const big = await fetch(`${base}/usuarios/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ correo: 'a@b.co', contraseña: 'x'.repeat(2 * 1024 * 1024) }),
      });
      assert.equal(big.status, 413);
      assert.ok(!(await big.text()).includes('node_modules'));
    },
  );
});
