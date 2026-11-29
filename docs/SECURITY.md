# Seguridad

## Modelo

- **Autenticación:** JWT HS256 (algoritmo fijado, `issuer` verificado), contraseñas con bcrypt (12 rondas en producción).
- **Autorización en el servidor:** tabla única de permisos en [`backend/src/policies.js`](../backend/src/policies.js). La interfaz oculta opciones, pero la API es quien decide.
- **Sesión viva:** el usuario se consulta en cada petición; eliminar o degradar a alguien surte efecto al instante y cambiar la contraseña invalida los tokens previos.
- **Fuerza bruta:** bloqueo temporal por IP+correo y por IP; el mensaje de error de login es idéntico exista o no el correo, y la comprobación consume el mismo tiempo.
- **Entradas:** validación estricta de todos los cuerpos, consultas SQL siempre parametrizadas, ids UUID verificados, listas blancas de columnas en actualizaciones.
- **Archivos:** tipo verificado por contenido (firma binaria) y extensión, nombre saneado, descarga siempre como `attachment`, tamaño limitado.
- **Cabeceras:** `nosniff`, `X-Frame-Options: DENY`, `no-store`, CSP restrictiva, HSTS en producción. CORS por lista blanca.
- **Errores:** respuesta uniforme sin trazas ni detalles internos; el detalle va solo a los logs con `requestId`.
- **Secretos:** nada en el repositorio; configuración validada al arrancar; logs con redacción.
- **Contenedor:** usuario no root, imagen mínima, healthcheck.
- **Dependencias:** `npm audit` en CI; `multer` en 2.x.

## Lista de comprobación antes de producción

- [ ] `JWT_SECRET` aleatorio de ≥ 32 caracteres, distinto por entorno y guardado en un gestor de secretos.
- [ ] Contraseña de PostgreSQL robusta; base de datos no expuesta a Internet.
- [ ] HTTPS en el proxy y `API_BASE_URL` con `https://`.
- [ ] `CORS_ORIGINS` limitado a tus dominios; `TRUST_PROXY` configurado.
- [ ] `SEED_DEMO_DATA` **sin** definir (el servidor lo rechaza igualmente).
- [ ] Primer Supervisor creado y `ADMIN_PASSWORD` retirada del entorno.
- [ ] Backups automáticos y restauración probada.
- [ ] Android: keystore propio y `key.properties` (no publicar con la clave de debug).
- [ ] Revisar `npm audit` y actualizar dependencias periódicamente.

## Limitaciones conocidas

- El token vive en memoria en la app: no hay "recordarme". Es deliberado.
- Límite de peticiones y bloqueo de login **por instancia**; con varias réplicas, refuérzalos en el proxy.
- No hay recuperación de contraseña por correo ni doble factor; un Supervisor restablece contraseñas.
- Los adjuntos se guardan en PostgreSQL (simple y con backup unificado); para volúmenes grandes conviene almacenamiento de objetos.
- No se ha realizado una auditoría de seguridad independiente ni pruebas de penetración.

## Reportar una vulnerabilidad

Escribe de forma privada al responsable del proyecto; no abras un issue público con detalles explotables.
