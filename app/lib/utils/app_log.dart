import 'package:flutter/foundation.dart';

/// Registro mínimo de la app.
///
/// - En *release* solo se emiten advertencias y errores (nunca cuerpos de respuesta,
///   tokens ni datos personales).
/// - En desarrollo se emite todo con `debugPrint`, que además no se trunca.
class AppLog {
  AppLog._();

  /// Mensaje de depuración (solo en modo debug/profile).
  static void d(String message) {
    if (!kReleaseMode) debugPrint('[DEBUG] $message');
  }

  static void i(String message) {
    if (!kReleaseMode) debugPrint('[INFO] $message');
  }

  static void w(String message) => debugPrint('[WARN] $message');

  static void e(String message, [Object? error, StackTrace? stack]) {
    debugPrint('[ERROR] $message${error != null ? ' -> $error' : ''}');
    if (stack != null && !kReleaseMode) debugPrint(stack.toString());
  }
}
