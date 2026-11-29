import 'package:flutter_test/flutter_test.dart';

import 'package:login_app/services/auth_session.dart';

void main() {
  final session = AuthSession.instance;

  setUp(session.clear);

  test('sin sesión no hay cabecera de autorización', () {
    expect(session.isAuthenticated, isFalse);
    expect(session.authHeaders, isEmpty);
    expect(session.rol, isNull);
  });

  test('start expone token, rol e id', () {
    session.start(
      token: 'abc.def.ghi',
      usuario: {'id': 'u-1', 'rol': 'Cont'},
    );

    expect(session.isAuthenticated, isTrue);
    expect(session.authHeaders, {'Authorization': 'Bearer abc.def.ghi'});
    expect(session.rol, 'Cont');
    expect(session.userId, 'u-1');
  });

  test('clear elimina la sesión', () {
    session.start(token: 't', usuario: {'id': '1', 'rol': 'Op'});
    session.clear();

    expect(session.isAuthenticated, isFalse);
    expect(session.usuario, isNull);
  });

  test('markExpired limpia la sesión y notifica una sola vez', () {
    session.start(token: 't', usuario: {'id': '1', 'rol': 'Op'});
    final before = session.expired.value;

    session.markExpired();
    session.markExpired(); // ya no hay sesión: no vuelve a notificar

    expect(session.isAuthenticated, isFalse);
    expect(session.expired.value, before + 1);
  });

  test('el usuario guardado no es modificable desde fuera', () {
    session.start(token: 't', usuario: {'id': '1', 'rol': 'Op'});

    expect(() => session.usuario!['rol'] = 'Supervisor', throwsUnsupportedError);
  });
}
