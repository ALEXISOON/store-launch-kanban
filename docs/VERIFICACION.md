# Qué se verificó y qué debes comprobar tú

Este proyecto se pulió en un entorno sin acceso a los registros de paquetes (npm, pub.dev) ni SDK de Flutter. Por eso unas partes se ejecutaron y otras solo se revisaron. Antes de desplegar, ejecuta esta lista; debería tardar unos 15 minutos.

## Ya verificado (ejecutado)

- Migraciones sobre PostgreSQL 16 real: base nueva, actualización desde el esquema antiguo, idempotencia y fallo controlado ante correos duplicados.
- Las 38 sentencias SQL de los repositorios, preparadas contra el esquema real.
- 67 pruebas unitarias (validación, contraseñas, políticas, tokens, límites, configuración, errores, subidas).
- Lint y formato del backend; todos los `require` y exportaciones del backend resuelven.
- Sintaxis de los 82 archivos Dart (analizador sintáctico) y resolución de todos los `import` de la app.

## Solo revisado leyendo el código (no ejecutado)

- Arranque real de Express, rutas y middleware (las dependencias no se pudieron instalar).
- Pruebas de integración `backend/test/integration` (existen, pero no se ejecutaron).
- Compilación, `flutter analyze` y `flutter test` de la app; los tests de Flutter están escritos pero sin ejecutar.
- `Dockerfile`, `docker-compose*.yml` y el workflow de CI.

## Comprobaciones recomendadas

```bash
# 1. Backend
cd backend && npm ci
npm run lint && npm run format:check && npm test
TEST_DATABASE_URL=postgresql://postgres:postgres@localhost:5432/kanban_launch_test npm run test:integration
npm audit --omit=dev

# 2. App
cd ../app && flutter pub get
flutter analyze --no-fatal-infos
flutter test

# 3. Contenedores
cd .. && cp .env.docker.example .env      # completa DB_PASSWORD y JWT_SECRET
docker compose up -d --build
curl -f http://localhost:3000/health/ready
```

## Prueba manual mínima (10 pasos)

1. Inicia sesión como Supervisor (`admin@kanban.test` en desarrollo).
2. Crea un usuario de cada tipo de administrador y comprueba que un administrador solo ve su equipo.
3. Como `A.R`, crea una solicitud con un PDF; como `Cont`, descárgala y apruébala.
4. Intenta subir un `.exe` renombrado a `.pdf`: debe rechazarse.
5. Crea un proceso, listas y tarjetas; mueve una tarjeta a "hecho" y comprueba la fecha de completado.
6. Cambia la contraseña de un usuario con sesión abierta en otro navegador: esa sesión debe volver al login.
7. Falla 10 veces el login de un correo: debe bloquear temporalmente.
8. Detén PostgreSQL: `/health/ready` debe devolver 503 y la API no debe filtrar detalles.
9. Reinicia la API con la base ya creada: debe decir "Base de datos al día".
10. Compila la app en release sin `API_BASE_URL`: debe mostrar el error de configuración.

Si algo falla, el mensaje de error incluye un `requestId` para localizarlo en los logs.
