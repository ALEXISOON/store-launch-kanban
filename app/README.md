# Store Launch Kanban · App Flutter

Cliente Web / Android / iOS / escritorio del sistema de aperturas. El paquete Dart se llama `login_app` por compatibilidad con el código existente.

## Ejecutar

```bash
flutter pub get
flutter run -d chrome                                   # API en http://localhost:3000
flutter run                                             # Android: usa 10.0.2.2 automáticamente
flutter run --dart-define=API_BASE_URL=http://192.168.1.50:3000   # móvil físico / otro servidor
```

## Compilar para producción

`API_BASE_URL` es **obligatoria** en release (sin ella la app muestra un error de configuración en lugar de apuntar a `localhost`).

```bash
flutter build web --release --dart-define=API_BASE_URL=https://api.tuempresa.com
flutter build appbundle --release --dart-define=API_BASE_URL=https://api.tuempresa.com
```

- **Web:** sirve `build/web` por HTTPS y añade su origen a `CORS_ORIGINS` en el backend.
- **Android:** copia `android/key.properties.example` a `android/key.properties`, crea el keystore y rellénalo. Sin ese archivo el build funciona pero queda firmado con la clave de debug y **no es publicable**. En release solo se permite HTTPS.
- **iOS/macOS:** el bundle id es `com.kanban.store`; ajusta equipo de firma en Xcode.

## Estructura

| Ruta | Contenido |
| :-- | :-- |
| `lib/config/api_config.dart` | URL del backend (`API_BASE_URL`) |
| `lib/services/auth_session.dart` | Token y usuario en memoria; aviso de sesión caducada |
| `lib/services/http_client.dart` | Cliente HTTP autenticado (se importa como `http`) |
| `lib/services/api_service.dart` | Llamadas a procesos, listas, tarjetas y gráficas |
| `lib/login/` | Inicio de sesión y enrutado por rol |
| `lib/ROLES/*`, `lib/super usario/` | Pantallas por rol |

El token JWT **no se persiste**: al cerrar la app hay que iniciar sesión de nuevo. Cualquier 401 con sesión activa devuelve al login.

## Pruebas

```bash
flutter analyze --no-fatal-infos
flutter test
```

## Deuda técnica conocida

Las pantallas de cada rol (`lib/ROLES/*`) son copias casi idénticas entre sí. No se unificaron porque no hay forma de verificar visualmente el resultado sin ejecutar la app; es la mejora de mantenibilidad con mayor retorno (un único tablero parametrizado por rol).
