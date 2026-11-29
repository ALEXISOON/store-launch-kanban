import 'package:flutter_test/flutter_test.dart';

import 'package:login_app/config/api_config.dart';

String resolve({
  String configured = '',
  bool isWeb = false,
  bool isAndroid = false,
  bool isRelease = false,
}) =>
    ApiConfig.resolveForTest(
      configured: configured,
      isWeb: isWeb,
      isAndroid: isAndroid,
      isRelease: isRelease,
    );

void main() {
  test('usa API_BASE_URL cuando está definida y quita la barra final', () {
    expect(resolve(configured: 'https://api.kanban.test/'), 'https://api.kanban.test');
    expect(resolve(configured: ' https://api.kanban.test '), 'https://api.kanban.test');
  });

  test('en desarrollo usa localhost o 10.0.2.2 en el emulador de Android', () {
    expect(resolve(), 'http://localhost:3000');
    expect(resolve(isWeb: true), 'http://localhost:3000');
    expect(resolve(isAndroid: true), 'http://10.0.2.2:3000');
  });

  test('en web el valor de Android no aplica', () {
    expect(resolve(isWeb: true, isAndroid: true), 'http://localhost:3000');
  });

  test('en release sin API_BASE_URL falla de forma explícita', () {
    expect(() => resolve(isRelease: true), throwsStateError);
  });

  test('en release con API_BASE_URL funciona', () {
    expect(resolve(isRelease: true, configured: 'https://api.kanban.test'), 'https://api.kanban.test');
  });
}
