import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:login_app/config/api_config.dart';
import 'package:login_app/services/auth_session.dart';
import 'package:login_app/services/http_client.dart' as http;
import 'package:login_app/utils/app_log.dart';
import 'package:login_app/ROLES/A.R/ar.dart';
import 'package:login_app/ROLES/A.R/ar_user.dart';
import 'package:login_app/ROLES/CONT/cont.dart';
import 'package:login_app/ROLES/CONT/cont_usert.dart';
import 'package:login_app/ROLES/CX/cx.dart';
import 'package:login_app/ROLES/CX/cx_user.dart';
import 'package:login_app/ROLES/SD/sd.dart';
import 'package:login_app/ROLES/SD/sd_user.dart';
import 'package:login_app/ROLES/SIR/sir.dart';
import 'package:login_app/ROLES/SIR/sir_usert.dart';
import 'package:login_app/ROLES/Operaciones/op.dart';
import 'package:login_app/super%20usario/home_page.dart';
import 'package:login_app/ROLES/swt/sw.dart';
import 'package:login_app/ROLES/swt/sw_usert.dart';

class LoginScreen1 extends StatefulWidget {
  const LoginScreen1({super.key});

  @override
  State<LoginScreen1> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen1> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _passwordVisible = false;

  @override
  void initState() {
    super.initState();
    // Llegar al login (cierre de sesión, token caducado, arranque) siempre limpia la sesión.
    AuthSession.instance.clear();
  }

  Widget _getDestinationForRole(String? userRole) {
    switch (userRole) {
      case 'Supervisor':
        return const DashboardPage();
      case 'Op':
        return const DashboardPage22();
      case 'SWT':
        return DashboardSwt();
      case 'SWT_USER':
        return DashboardSwt_usert();
      case 'Cont':
        return const DashboardCont();
      case 'Cont_USER':
        return DashboardCont_user();
      case 'A.R':
        return DashboardAr();
      case 'A.R_USER':
        return DashboardAr_user();
      case 'CX':
        return const DashboardCx();
      case 'CX_USER':
        return DashboardCx_USERT();
      case 'SIR':
        return DashboardSir();
      case 'SIR_USER':
        return DashboardSir_USERT();
      case 'SD':
        return DashboardSD();
      case 'SD_USER':
        return DashboardSD_user();
      default:
        return const DashboardPage();
    }
  }

  Future<void> _login() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);

      try {
        final response = await http.post(
          Uri.parse('${ApiConfig.baseUrl}/usuarios/login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'correo': _emailController.text.trim(),
            'contraseña': _passwordController.text,
          }),
        );

        if (!mounted) return;
        setState(() => _isLoading = false);

        if (response.statusCode == 200) {
          final Map<String, dynamic> responseData = json.decode(response.body);
          final usuario = responseData['usuario'];
          final token = responseData['token'];
          if (usuario is! Map<String, dynamic> || token is! String) {
            throw const FormatException('Respuesta de login inválida');
          }
          AuthSession.instance.start(token: token, usuario: usuario);
          final String? userRole = usuario['rol'] as String?;
          AppLog.i('Sesión iniciada (rol: $userRole)');

          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => _getDestinationForRole(userRole),
            ),
          );
        } else {
          String errorMessage = 'Correo o contraseña incorrectos';
          try {
            final errorBody = jsonDecode(response.body);
            if (errorBody is Map) {
              final detail = errorBody['error'] ?? errorBody['msg'];
              if (detail is String && detail.isNotEmpty) errorMessage = detail;
            }
          } catch (_) {}

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMessage, style: const TextStyle(color: Colors.white)),
              backgroundColor: Colors.red[800],
              behavior: SnackBarBehavior.floating,
              margin: const EdgeInsets.all(16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          );
        }
      } catch (e) {
        if (!mounted) return;
        setState(() => _isLoading = false);
        AppLog.e('Fallo de login', e);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'No se pudo conectar con el servidor. Verifica tu conexión e inténtalo de nuevo.',
                style: const TextStyle(color: Colors.white)),
            backgroundColor: Colors.red[800],
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Color(0xFFEEEEEE)],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            child: Container(
              width: 350,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withValues(alpha: 0.1),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      'Iniciar sesión',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[800],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 32),
                    TextFormField(
                      controller: _emailController,
                      decoration: InputDecoration(
                        labelText: 'Correo',
                        labelStyle: TextStyle(color: Colors.grey[700]),
                        border: const OutlineInputBorder(),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[400]!),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.red[800]!),
                        ),
                        prefixIcon: Icon(Icons.email, color: Colors.red[800]),
                      ),
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Ingrese su correo';
                        }
                        if (!value.contains('@')) {
                          return 'Ingrese un correo válido';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: !_passwordVisible,
                      decoration: InputDecoration(
                        labelText: 'Contraseña',
                        labelStyle: TextStyle(color: Colors.grey[700]),
                        border: const OutlineInputBorder(),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey[400]!),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.red[800]!),
                        ),
                        prefixIcon: Icon(Icons.lock, color: Colors.red[800]),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _passwordVisible ? Icons.visibility : Icons.visibility_off,
                            color: Colors.red[800],
                          ),
                          onPressed: () {
                            setState(() {
                              _passwordVisible = !_passwordVisible;
                            });
                          },
                        ),
                      ),
                      textAlign: TextAlign.center,
                      validator: (value) => (value == null || value.isEmpty) ? 'Ingrese su contraseña' : null,
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _isLoading ? null : _login,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red[800],
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        elevation: 5,
                      ),
                      child: _isLoading
                          ? const CircularProgressIndicator(
                              color: Colors.white,
                            )
                          : const Text(
                              'Ingresar',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }
}