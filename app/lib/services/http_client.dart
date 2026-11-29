import 'dart:convert';

import 'package:http/http.dart' as h;

import 'package:login_app/config/api_config.dart';
import 'package:login_app/services/auth_session.dart';

// Se reexportan los tipos que las pantallas usan a través del alias `http`, de modo que
// `import '.../http_client.dart' as http;` es un sustituto directo de `package:http`.
export 'package:http/http.dart'
    show Response, StreamedResponse, MultipartFile, ClientException;

/// Cliente HTTP de la app: añade el token JWT, un `Content-Type` JSON por defecto para
/// cuerpos de texto, un timeout y la gestión de sesión caducada (401).
///
/// Mantiene la misma forma que `package:http` (`get/post/put/patch/delete`) para poder
/// sustituir el import sin cambiar las llamadas existentes.

Map<String, String> _headers(Map<String, String>? headers, {required bool hasBody}) {
  final merged = <String, String>{...AuthSession.instance.authHeaders};
  if (headers != null) merged.addAll(headers);
  if (hasBody &&
      !merged.keys.any((k) => k.toLowerCase() == 'content-type')) {
    merged['Content-Type'] = 'application/json; charset=utf-8';
  }
  return merged;
}

Future<T> _guard<T extends h.BaseResponse>(Future<T> request, bool hadToken) async {
  final response = await request.timeout(ApiConfig.requestTimeout);
  // 401 con una sesión que existía => token caducado/revocado. Un 401 de /login (sin
  // sesión previa) es simplemente "credenciales incorrectas" y no debe expulsar a nadie.
  if (response.statusCode == 401 && hadToken) {
    AuthSession.instance.markExpired();
  }
  return response;
}

Future<h.Response> get(Uri url, {Map<String, String>? headers}) {
  final had = AuthSession.instance.isAuthenticated;
  return _guard(h.get(url, headers: _headers(headers, hasBody: false)), had);
}

Future<h.Response> delete(
  Uri url, {
  Map<String, String>? headers,
  Object? body,
  Encoding? encoding,
}) {
  final had = AuthSession.instance.isAuthenticated;
  return _guard(
    h.delete(url,
        headers: _headers(headers, hasBody: body != null),
        body: body,
        encoding: encoding),
    had,
  );
}

Future<h.Response> post(
  Uri url, {
  Map<String, String>? headers,
  Object? body,
  Encoding? encoding,
}) {
  final had = AuthSession.instance.isAuthenticated;
  return _guard(
    h.post(url,
        headers: _headers(headers, hasBody: body != null),
        body: body,
        encoding: encoding),
    had,
  );
}

Future<h.Response> put(
  Uri url, {
  Map<String, String>? headers,
  Object? body,
  Encoding? encoding,
}) {
  final had = AuthSession.instance.isAuthenticated;
  return _guard(
    h.put(url,
        headers: _headers(headers, hasBody: body != null),
        body: body,
        encoding: encoding),
    had,
  );
}

Future<h.Response> patch(
  Uri url, {
  Map<String, String>? headers,
  Object? body,
  Encoding? encoding,
}) {
  final had = AuthSession.instance.isAuthenticated;
  return _guard(
    h.patch(url,
        headers: _headers(headers, hasBody: body != null),
        body: body,
        encoding: encoding),
    had,
  );
}

/// `MultipartRequest` autenticada (subida de archivos de solicitudes).
class MultipartRequest extends h.MultipartRequest {
  MultipartRequest(super.method, super.url) {
    headers.addAll(AuthSession.instance.authHeaders);
  }

  @override
  Future<h.StreamedResponse> send() {
    final had = AuthSession.instance.isAuthenticated;
    return _guard(super.send(), had);
  }
}
