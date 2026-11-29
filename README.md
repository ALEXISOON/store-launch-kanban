# Store-launch-kanban

Sistema de gestión de **store-launch-kanban**: solicitudes de apertura (Arquitectura → Contabilidad), procesos con tableros tipo Kanban, cronograma, gráficas, exportación a Excel y administración de usuarios por departamento.

| Parte | Tecnología | Carpeta |
| :-- | :-- | :-- |
| API REST | Node.js 22 · Express 4 · PostgreSQL 16 | [`backend/`](backend) |
| Aplicación | Flutter 3.7+ (Web, Android, iOS, escritorio) | [`app/`](app) |

## Inicio rápido (desarrollo)

Requisitos: Node.js 22+, PostgreSQL 16 en marcha y Flutter 3.7+.

```bash
# 1) API
cd backend
cp .env.example .env          # ajusta DB_USER / DB_PASSWORD a tu PostgreSQL
npm install
npm start                     # crea la BD si falta, aplica migraciones y carga datos demo

# 2) App (otra terminal)
cd app
flutter pub get
flutter run -d chrome
```

Alternativa sin instalar PostgreSQL: `docker compose -f docker-compose.dev.yml up`.

En desarrollo (`SEED_DEMO_DATA=true`) se crean usuarios de todos los roles con la contraseña **`KanbanDemo2026!`**:

| Rol | Correo | Rol | Correo |
| :-- | :-- | :-- | :-- |
| Supervisor | `admin@kanban.test` | Operaciones (`Op`) | `op@kanban.test` |
| Arquitectura (`A.R`) | `ar@kanban.test` | `A.R_USER` | `ar_user@kanban.test` |
| Contabilidad (`Cont`) | `cont@kanban.test` | `Cont_USER` | `cont_user@kanban.test` |
| Customer Experience (`CX`) | `cx@kanban.test` | `CX_USER` | `cx_user@kanban.test` |
| Service Desk (`SD`) | `sd@kanban.test` | `SD_USER` | `sd_user@kanban.test` |
| Redes (`SIR`) | `sir@kanban.test` | `SIR_USER` | `sir_user@kanban.test` |
| Software (`SWT`) | `swt@kanban.test` | `SWT_USER` | `swt_user@kanban.test` |

> Estas cuentas **nunca** existen en producción: el servidor se niega a arrancar con `SEED_DEMO_DATA=true` fuera de desarrollo.

La app detecta `localhost` (web/escritorio) o `10.0.2.2` (emulador Android). Para otro destino:
`flutter run --dart-define=API_BASE_URL=http://192.168.1.50:3000`.

## Roles y permisos

Definidos en un único archivo: [`backend/src/policies.js`](backend/src/policies.js).

| Acción | Quién |
| :-- | :-- |
| Crear solicitudes de apertura | Supervisor, `A.R`, `A.R_USER` |
| Ver solicitudes y descargar adjuntos | Supervisor, `A.R`, `A.R_USER`, `Cont`, `Cont_USER` |
| Aprobar / rechazar / eliminar solicitudes | Supervisor, `Cont`, `Cont_USER` |
| Procesos, listas, tarjetas y gráficas | Cualquier usuario autenticado |
| Gestionar usuarios | Supervisor (todos los roles); cada administrador de departamento, solo su equipo `*_USER` |

Siempre debe existir al menos un Supervisor; nadie puede eliminarse ni cambiarse el rol a sí mismo.

## Producción

Guía completa en [`docs/DEPLOYMENT.md`](docs/DEPLOYMENT.md). Resumen:

```bash
cp .env.docker.example .env   # DB_PASSWORD, JWT_SECRET (≥32 car.), CORS_ORIGINS, ADMIN_EMAIL/ADMIN_PASSWORD
docker compose up -d --build  # PostgreSQL + API (migraciones automáticas)
# Detrás de un proxy HTTPS. Compila la app con:
flutter build web --release --dart-define=API_BASE_URL=https://api.tuempresa.com
```

## Documentación

- [`docs/API.md`](docs/API.md): referencia de endpoints, errores y límites.
- [`docs/DEPLOYMENT.md`](docs/DEPLOYMENT.md): despliegue, variables, backups, operación.
- [`docs/SECURITY.md`](docs/SECURITY.md): modelo de seguridad y lista de comprobación previa a producción.
- [`docs/VERIFICACION.md`](docs/VERIFICACION.md): qué se verificó, qué no, y comprobaciones previas al despliegue.
- [`CHANGELOG.md`](CHANGELOG.md): qué cambió respecto a la versión anterior (y cambios que rompen compatibilidad).
- [`backend/`](backend) y [`app/README.md`](app/README.md): detalles de cada parte.

## Calidad

```bash
cd backend
npm run lint && npm run format:check
npm test                                              # pruebas unitarias (sin base de datos)
TEST_DATABASE_URL=postgresql://... npm run test:integration   # pruebas de API contra PostgreSQL real
cd ../app && flutter analyze && flutter test
```

La integración continua ([`.github/workflows/ci.yml`](.github/workflows/ci.yml)) ejecuta todo lo anterior en cada push.
