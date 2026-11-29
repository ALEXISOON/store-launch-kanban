import 'package:flutter/material.dart';

import 'package:login_app/config/api_config.dart';
import 'package:login_app/login/login.dart';
import 'package:login_app/services/auth_session.dart';
import 'package:login_app/utils/app_log.dart';

/// Permite navegar (volver al login) desde fuera del árbol de widgets, p. ej. cuando el
/// servidor rechaza el token.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> messengerKey =
    GlobalKey<ScaffoldMessengerState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Valida la configuración al arrancar: una compilación de producción sin
  // API_BASE_URL debe fallar de forma visible, no al primer intento de login.
  try {
    AppLog.i('API: ${ApiConfig.baseUrl}');
  } on StateError catch (e) {
    runApp(ConfigErrorApp(message: e.message));
    return;
  }

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AppLog.e('Error de Flutter', details.exception, details.stack);
  };

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    AuthSession.instance.expired.addListener(_onSessionExpired);
  }

  @override
  void dispose() {
    AuthSession.instance.expired.removeListener(_onSessionExpired);
    super.dispose();
  }

  void _onSessionExpired() {
    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen1()),
      (route) => false,
    );
    messengerKey.currentState?.showSnackBar(
      const SnackBar(
        content: Text('Tu sesión expiró. Inicia sesión nuevamente.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Store Launch Kanban',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      scaffoldMessengerKey: messengerKey,
      home: const LoginScreen1(),
    );
  }
}

/// Pantalla mostrada si la compilación no tiene la configuración necesaria.
class ConfigErrorApp extends StatelessWidget {
  const ConfigErrorApp({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Configuración incompleta\n\n$message',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
