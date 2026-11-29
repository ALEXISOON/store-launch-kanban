# Changelog

## 3.0.0

Reescritura de la API y endurecimiento para producción. La app Flutter conserva su interfaz.

### Cambios que rompen compatibilidad (leer antes de actualizar)

- **Autenticación obligatoria.** Antes la API no verificaba el token: cualquiera podía leer y modificar datos. Ahora todas las rutas, salvo `POST /usuarios/login` y `/health`, exigen `Authorization: Bearer <jwt>`. La app incluida ya lo envía; clientes propios deben actualizarse.
- **Estado de proceso `echo` → `hecho`.** Se corrigió el error tipográfico. La migración `002` actualiza los datos existentes y la API sigue aceptando `echo` como sinónimo de entrada, pero siempre responde `hecho`.
- **Política de contraseñas:** mínimo 8 caracteres, sin contraseñas comunes ni igual al correo. Las cuentas demo ya no usan `123456`.
- **Sin datos demo en producción.** El primer Supervisor se crea con `ADMIN_EMAIL`/`ADMIN_PASSWORD` o `npm run admin:create`.
- **Configuración obligatoria en producción:** `JWT_SECRET` (≥32 caracteres), credenciales de base de datos explícitas. El servidor no arranca sin ellas.
- **Node.js 22+** y **PostgreSQL 16** recomendados.
- Formato de error unificado: `{ "error": "...", "code": "...", "details"?, "requestId": "..." }`.
- Los permisos ahora se aplican en el servidor (antes solo la interfaz los ocultaba).

### Backend

- Reestructurado en módulos (config, rutas, repositorios, validación, middleware); sin dependencias de ejecución nuevas.
- Migraciones SQL versionadas con bloqueo consultivo (`schema_migrations`), compatibles con bases de datos existentes.
- Validación estricta de entradas, subidas verificadas por contenido (PDF, imágenes, Office), `Content-Disposition` seguro.
- Protección contra fuerza bruta en login, límite de peticiones por IP, cabeceras de seguridad, CORS por lista blanca, límite de cuerpo JSON.
- La sesión se revalida contra la base de datos en cada petición; cambiar la contraseña invalida los tokens anteriores.
- Protección del último Supervisor y de auto-eliminación, con transacciones.
- Logs JSON con redacción de secretos e identificador de petición; sondas `/health` y `/health/ready`; cierre ordenado.
- Dockerfile (usuario no root, healthcheck), `docker-compose` de producción y de desarrollo, CI en GitHub Actions.
- `multer` actualizado a 2.x (vulnerabilidades corregidas).

### App Flutter

- Sesión con token en memoria y cliente HTTP autenticado; cierre de sesión automático si el token expira.
- `API_BASE_URL` por `--dart-define` (en release es obligatoria).
- Corregidas importaciones inválidas (`../../login/login.dart`) que impedían compilar `custom.dart`, `custom_user.dart` y `custom_drawer.dart`.
- Android: permiso `INTERNET` en release (faltaba), identificador propio `com.kanban.store`, firma de release por `key.properties`.
- Marca, manifiesto web y metadatos actualizados; `print` → registro controlado; `withOpacity` → `withValues`.
- Pruebas reales (configuración, sesión, cliente HTTP, pantalla de login) en lugar de la plantilla del contador.
