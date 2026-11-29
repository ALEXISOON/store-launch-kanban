import 'package:flutter/foundation.dart'
    show kIsWeb, kReleaseMode, defaultTargetPlatform, TargetPlatform;

/// URL base del backend.
///
/// Se define al compilar, sin tocar el código:
///
/// ```
/// flutter run   --dart-define=API_BASE_URL=http://192.168.1.50:3000
/// flutter build apk --release --dart-define=API_BASE_URL=https://api.midominio.com
/// ```
///
/// Si no se indica, en desarrollo se usa `localhost` (web/escritorio) o `10.0.2.2`
/// (emulador de Android). En modo *release* la URL es obligatoria: una compilación
/// de producción sin `API_BASE_URL` falla de forma explícita en lugar de apuntar a
/// un `localhost` que nunca existirá en el dispositivo del usuario.
class ApiConfig {
  ApiConfig._();

  static const String _configured = String.fromEnvironment('API_BASE_URL');

  /// Versión sin barra final, lista para concatenar rutas (`$baseUrl/usuarios`).
  static String get baseUrl {
    final url = _resolve(
      configured: _configured,
      isWeb: kIsWeb,
      isAndroid: defaultTargetPlatform == TargetPlatform.android,
      isRelease: kReleaseMode,
    );
    return url;
  }

  /// Timeout por defecto de las peticiones HTTP.
  static const Duration requestTimeout = Duration(seconds: 30);

  /// Separada de [baseUrl] para poder probarla sin depender de la plataforma.
  static String resolveForTest({
    required String configured,
    required bool isWeb,
    required bool isAndroid,
    required bool isRelease,
  }) =>
      _resolve(
        configured: configured,
        isWeb: isWeb,
        isAndroid: isAndroid,
        isRelease: isRelease,
      );

  static String _resolve({
    required String configured,
    required bool isWeb,
    required bool isAndroid,
    required bool isRelease,
  }) {
    final trimmed = configured.trim();
    if (trimmed.isNotEmpty) {
      return trimmed.endsWith('/')
          ? trimmed.substring(0, trimmed.length - 1)
          : trimmed;
    }
    if (isRelease) {
      throw StateError(
        'Falta API_BASE_URL. Compila con '
        '--dart-define=API_BASE_URL=https://tu-api.example.com',
      );
    }
    if (!isWeb && isAndroid) {
      // En el emulador de Android, 10.0.2.2 apunta al localhost del equipo anfitrión.
      return 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }
}
