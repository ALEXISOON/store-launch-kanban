import 'package:flutter/foundation.dart';

/// Sesión del usuario autenticado.
///
/// El token JWT solo vive en memoria: no se escribe en `localStorage` ni en disco, de
/// modo que un XSS en web o un dispositivo extraviado no exponen credenciales
/// persistentes. Al cerrar la app hay que iniciar sesión de nuevo (el token caduca
/// igualmente en el servidor, por defecto a las 8 h).
class AuthSession {
  AuthSession._();

  static final AuthSession instance = AuthSession._();

  String? _token;
  Map<String, dynamic>? _usuario;

  /// Se incrementa cuando el servidor rechaza el token (401 con sesión activa).
  /// La app escucha este valor para volver al login.
  final ValueNotifier<int> expired = ValueNotifier<int>(0);

  bool get isAuthenticated => _token != null && _token!.isNotEmpty;
  String? get token => _token;
  Map<String, dynamic>? get usuario => _usuario;
  String? get rol => _usuario?['rol'] as String?;
  String? get userId => (_usuario?['id'] ?? _usuario?['_id']) as String?;

  void start({required String token, required Map<String, dynamic> usuario}) {
    _token = token;
    _usuario = Map<String, dynamic>.unmodifiable(usuario);
  }

  /// Cierra la sesión local (cierre voluntario o inicio de la pantalla de login).
  void clear() {
    _token = null;
    _usuario = null;
  }

  /// El servidor rechazó el token: se limpia y se avisa a la UI.
  void markExpired() {
    if (!isAuthenticated) return;
    clear();
    expired.value++;
  }

  /// Cabeceras de autenticación para peticiones al backend.
  Map<String, String> get authHeaders =>
      isAuthenticated ? {'Authorization': 'Bearer $_token'} : const {};
}
