# Despliegue

## Requisitos

PostgreSQL 16 (gestionado o contenedor), un host con Docker (o Node.js 22) y un proxy inverso con **HTTPS** (nginx, Caddy, Traefik, balanceador de la nube).

## 1. Variables de entorno

Plantillas: [`.env.docker.example`](../.env.docker.example) (compose) y [`backend/.env.production.example`](../backend/.env.production.example).

| Variable | Obligatoria | Descripción |
| :-- | :-- | :-- |
| `NODE_ENV` | sí | `production` (cualquier valor distinto de `development`/`test` se trata como producción) |
| `JWT_SECRET` | sí | ≥ 32 caracteres aleatorios: `node -e "console.log(require('crypto').randomBytes(48).toString('hex'))"` |
| `DB_HOST` `DB_PORT` `DB_USER` `DB_PASSWORD` `DB_NAME` | sí | O `DATABASE_URL`. `DB_SSL=true` si la base exige TLS |
| `CORS_ORIGINS` | si usas Flutter Web | Orígenes permitidos separados por coma |
| `TRUST_PROXY` | detrás de proxy | Nº de proxies (normalmente `1`); sin esto el límite de peticiones ve la IP del proxy |
| `ADMIN_EMAIL` `ADMIN_PASSWORD` | primer arranque | Crea el primer Supervisor si no existe ninguno. Retíralas después |
| `AUTO_MIGRATE` | no | `true` por defecto: aplica migraciones al iniciar |

El servidor **falla al arrancar** si falta o es débil alguna variable obligatoria, en lugar de funcionar inseguro.

## 2. Arrancar

```bash
cp .env.docker.example .env      # completa los valores
docker compose up -d --build
docker compose logs -f api       # debe mostrar "Base de datos al día" y "API Store Launch Kanban escuchando"
curl http://localhost:3000/health/ready
```

Sin Docker: `cd backend && npm ci --omit=dev && NODE_ENV=production npm start` (gestiona el proceso con systemd/pm2).

## 3. Proxy HTTPS (ejemplo Caddy)

```
api.tuempresa.com {
    reverse_proxy 127.0.0.1:3000
}
```

La API añade `Strict-Transport-Security` en producción; no expongas el puerto 3000 directamente a Internet.

## 4. App

```bash
flutter build web --release --dart-define=API_BASE_URL=https://api.tuempresa.com
```

Sirve `app/build/web` como sitio estático por HTTPS y añade su origen a `CORS_ORIGINS`. Para Android/iOS ver [`app/README.md`](../app/README.md).

## Operación

- **Migraciones:** automáticas al iniciar (con bloqueo, seguras con varias réplicas). Manual: `npm run migrate`. Las migraciones aplicadas se registran en `schema_migrations`; no edites una ya aplicada, crea otra numerada.
- **Backups:** programa `pg_dump` diario y prueba la restauración:
  `docker compose exec db pg_dump -U $DB_USER -Fc $DB_NAME > backup.dump`.
  Los adjuntos viven **dentro de PostgreSQL**, así que el volcado los incluye.
- **Actualizar:** `git pull && docker compose up -d --build`. Haz backup antes.
- **Logs:** JSON por línea en stdout, con `requestId`. Nunca incluyen contraseñas ni tokens.
- **Rotar `JWT_SECRET`:** cierra todas las sesiones (los usuarios deben volver a entrar).
- **Recuperar acceso:** `ADMIN_EMAIL=… ADMIN_PASSWORD=… npm run admin:create` solo crea un Supervisor si no existe ninguno; si hay uno que no recuerda su clave, restablécela con otro Supervisor desde la app.
- **Escalado:** la API es sin estado salvo el límite de peticiones y el bloqueo de login, que son **por instancia** (en memoria). Con varias réplicas el límite efectivo se multiplica; si necesitas límite global, aplícalo también en el proxy.
