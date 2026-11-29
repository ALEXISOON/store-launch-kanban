import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:login_app/main.dart';
import 'package:login_app/services/auth_session.dart';

void main() {
  setUp(AuthSession.instance.clear);

  testWidgets('arranca en la pantalla de inicio de sesión', (tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('Iniciar sesión'), findsOneWidget);
    expect(find.text('Correo'), findsOneWidget);
    expect(find.text('Contraseña'), findsOneWidget);
    expect(find.text('Ingresar'), findsOneWidget);
  });

  testWidgets('valida los campos vacíos sin llamar al servidor', (tester) async {
    await tester.pumpWidget(const MyApp());

    await tester.tap(find.text('Ingresar'));
    await tester.pump();

    expect(find.text('Ingrese su correo'), findsOneWidget);
    expect(find.text('Ingrese su contraseña'), findsOneWidget);
  });

  testWidgets('rechaza un correo sin arroba', (tester) async {
    await tester.pumpWidget(const MyApp());

    await tester.enterText(find.byType(TextFormField).first, 'no-es-un-correo');
    await tester.tap(find.text('Ingresar'));
    await tester.pump();

    expect(find.text('Ingrese un correo válido'), findsOneWidget);
  });

  testWidgets('la pantalla de login descarta cualquier sesión previa', (tester) async {
    AuthSession.instance.start(
      token: 'token-viejo',
      usuario: {'id': '1', 'rol': 'Supervisor'},
    );

    await tester.pumpWidget(const MyApp());

    expect(AuthSession.instance.isAuthenticated, isFalse);
  });
}
