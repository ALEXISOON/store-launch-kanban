import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as pkg;
import 'package:http/testing.dart';

import 'package:login_app/services/auth_session.dart';
import 'package:login_app/services/http_client.dart' as http;

void main() {
  final session = AuthSession.instance;
  final url = Uri.parse('https://api.kanban.test/procesos');

  setUp(session.clear);

  test('añade Authorization cuando hay sesión', () async {
    session.start(token: 'tok', usuario: {'id': '1', 'rol': 'Supervisor'});
    late pkg.BaseRequest seen;

    await pkg.runWithClient(
      () => http.get(url),
      () => MockClient((request) async {
        seen = request;
        return pkg.Response('[]', 200);
      }),
    );

    expect(seen.headers['Authorization'], 'Bearer tok');
  });

  test('no envía Authorization sin sesión', () async {
    late pkg.BaseRequest seen;

    await pkg.runWithClient(
      () => http.get(url),
      () => MockClient((request) async {
        seen = request;
        return pkg.Response('[]', 200);
      }),
    );

    expect(seen.headers.containsKey('Authorization'), isFalse);
  });

  test('un cuerpo de texto sin Content-Type se envía como JSON', () async {
    late pkg.BaseRequest seen;

    await pkg.runWithClient(
      () => http.post(url, body: jsonEncode({'a': 1})),
      () => MockClient((request) async {
        seen = request;
        return pkg.Response('{}', 201);
      }),
    );

    expect(seen.headers['Content-Type'], startsWith('application/json'));
  });

  test('respeta un Content-Type explícito', () async {
    late pkg.BaseRequest seen;

    await pkg.runWithClient(
      () => http.put(url, headers: {'Content-Type': 'text/plain'}, body: 'x'),
      () => MockClient((request) async {
        seen = request;
        return pkg.Response('{}', 200);
      }),
    );

    expect(seen.headers['Content-Type'], startsWith('text/plain'));
  });

  test('un 401 con sesión activa la cierra y avisa a la app', () async {
    session.start(token: 'tok', usuario: {'id': '1', 'rol': 'Supervisor'});
    final before = session.expired.value;

    final response = await pkg.runWithClient(
      () => http.get(url),
      () => MockClient((_) async => pkg.Response('{"error":"expirada"}', 401)),
    );

    expect(response.statusCode, 401);
    expect(session.isAuthenticated, isFalse);
    expect(session.expired.value, before + 1);
  });

  test('un 401 sin sesión (login fallido) no dispara la expiración', () async {
    final before = session.expired.value;

    await pkg.runWithClient(
      () => http.post(url, body: '{}'),
      () => MockClient((_) async => pkg.Response('{"error":"credenciales"}', 401)),
    );

    expect(session.expired.value, before);
  });

  test('otros errores no cierran la sesión', () async {
    session.start(token: 'tok', usuario: {'id': '1', 'rol': 'Supervisor'});

    await pkg.runWithClient(
      () => http.delete(url),
      () => MockClient((_) async => pkg.Response('{"error":"prohibido"}', 403)),
    );

    expect(session.isAuthenticated, isTrue);
  });
}
