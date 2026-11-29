# Referencia de la API

Base: `https://<tu-api>` · Formato: JSON (UTF-8), salvo la subida de archivos (`multipart/form-data`).

## Autenticación

`POST /usuarios/login` devuelve un JWT (HS256, 8 h por defecto). Todas las demás rutas (salvo `/health*`) exigen:

```
Authorization: Bearer <token>
```

El usuario se recarga de la base de datos en cada petición: si lo eliminan o cambian su rol, el efecto es inmediato; si cambia su contraseña, los tokens anteriores dejan de valer.

## Errores

```json
{ "error": "Mensaje legible", "code": "BAD_REQUEST", "details": { "campo": "motivo" }, "requestId": "…" }
```

| Estado | Significado |
| :-- | :-- |
| 400 | Datos inválidos (`details` indica el campo) |
| 401 | Sin sesión, token inválido/caducado (`SESSION_INVALID`) o credenciales incorrectas (`INVALID_CREDENTIALS`) |
| 403 | El rol no tiene permiso |
| 404 | No existe |
| 409 | Conflicto (correo o proceso duplicado, último Supervisor, referencia en uso) |
| 413 | Archivo o cuerpo demasiado grande |
| 415 | Codificación o tipo de contenido no soportado |
| 429 | Demasiados intentos (cabecera `Retry-After`) |
| 500 / 503 | Error interno (sin detalles) / base de datos no disponible |

El `requestId` también está en la cabecera `X-Request-Id` y en los logs del servidor.

## Sondas

| Método y ruta | Descripción |
| :-- | :-- |
| `GET /health` | Liveness: `{ "status": "ok" }` |
| `GET /health/ready` | Readiness: comprueba la base de datos (503 si falla) |

## Usuarios · `/usuarios`

| Método y ruta | Permiso | Descripción |
| :-- | :-- | :-- |
| `POST /login` | público | Body `{ "correo", "contraseña" }` → `{ msg, usuario, token, expiresIn }`. Bloqueo temporal tras demasiados fallos (por IP+correo) |
| `GET /me` | autenticado | Datos del usuario actual |
| `GET /` | Supervisor, administradores de departamento | Supervisor: todos. Administrador: su equipo `*_USER` |
| `POST /registro` | idem | `{ nombre, apellido, correo, contraseña, rol, ciudad, area }` → 201 `{ id }` |
| `PUT /:id` | idem | Campos opcionales; `contraseña` vacía = no cambiar |
| `DELETE /:id` | idem | No permite eliminarse a uno mismo ni al último Supervisor |

`ciudad`: Quito, Calderón, Tumbaco, Pomasqui, Centro Historico · `area`: Ventas, Marketing, TI, Recursos Humanos, Operaciones.
Contraseña: 8–72 bytes, no común, distinta del correo. Un administrador solo gestiona su rol `*_USER`; el Supervisor, todos.

## Solicitudes de apertura · `/solicitudes`

| Método y ruta | Permiso | Descripción |
| :-- | :-- | :-- |
| `POST /` | Supervisor, `A.R`, `A.R_USER` | `multipart/form-data`: `nombreTienda`, `direccion`, `justificacion`, `archivo` (opcional). Siempre nace `pendiente` |
| `GET /` · `GET /:id` | Supervisor, `A.R*`, `Cont*` | Listado / detalle. `archivo` indica metadatos, no el binario |
| `GET /:id/archivo` | idem | Descarga el adjunto (`Content-Disposition: attachment`) |
| `PATCH /:id` | Supervisor, `Cont*` | `{ "estado": "pendiente" \| "aprobada" \| "rechazada" \| "en revisión" }` |
| `DELETE /:id` | Supervisor, `Cont*` | Elimina |

Archivos: PDF, Word, Excel, JPG o PNG, máx. `UPLOAD_MAX_MB` (10 por defecto), uno por solicitud. Se valida el contenido real, no solo la extensión.

## Procesos · `/procesos`

Cualquier usuario autenticado. Los procesos se identifican por **nombre** (URL-codificado).

| Método y ruta | Descripción |
| :-- | :-- |
| `GET /` · `GET /:nombre` | Listar / detalle |
| `POST /` | `{ nombre, fechaInicio, fechaFin, estado? }`. 409 con `nombreColeccion` si ya existe |
| `PUT /:nombre` | Actualiza nombre, fechas o estado (`pendiente`, `en proceso`, `hecho`) |
| `DELETE /:nombre` | Elimina el proceso y todo lo asociado |
| `GET/POST /:nombre/lists` · `PUT/DELETE /:nombre/lists/:id` | Listas (columnas del tablero) |
| `GET/POST /:nombre/cards` · `PUT/DELETE /:nombre/cards/:id` | Tarjetas. `estado`: `pendiente`, `en_progreso`, `hecho`; `fechaCompletado` se deduce del estado |
| `GET/POST /:nombre/graficas` · `PUT/DELETE /:nombre/graficas/:id` | Configuración de gráficas |

Los ids de listas, tarjetas y gráficas son UUID; una tarjeta solo puede apuntar a una lista del mismo proceso.

## Límites por defecto

| Concepto | Valor | Variable |
| :-- | :-- | :-- |
| Peticiones por IP | 1000 / minuto | `RATE_LIMIT_MAX`, `RATE_LIMIT_WINDOW_MS` |
| Fallos de login por IP+correo | 10 / 15 min | `LOGIN_MAX_FAILURES`, `LOGIN_WINDOW_MS` |
| Cuerpo JSON | 1 MB | — |
| Archivo adjunto | 10 MB | `UPLOAD_MAX_MB` |
