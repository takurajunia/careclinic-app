import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final int statusCode;
  final String message;
  ApiException(this.statusCode, this.message);

  @override
  String toString() => message;
}

/// Persists the auth token in Android SharedPreferences through a small
/// platform channel in MainActivity (no third-party plugin needed).
class TokenStorage {
  static const MethodChannel _channel = MethodChannel('careclinic/storage');

  static Future<String?> read() async {
    try {
      return await _channel.invokeMethod<String>('getToken');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  static Future<void> write(String? token) async {
    try {
      await _channel.invokeMethod<void>('setToken', {'token': token});
    } on MissingPluginException {
      // Not on Android: token lives in memory only.
    } on PlatformException {
      // Ignore: the user will simply be asked to sign in again next launch.
    }
  }
}

class ApiService {
  /// Set at build time:
  ///   flutter build appbundle --dart-define=API_BASE_URL=https://<railway-domain>/api
  /// Falls back to the local dev server when not provided.
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://192.168.1.45:8000/api',
  );

  static const Duration _timeout = Duration(seconds: 30);

  static String? _token;

  /// Called once when the server rejects the token (expired or revoked).
  static void Function()? onUnauthorized;

  static bool get isSignedIn => _token != null;

  static Future<bool> loadSavedToken() async {
    _token = await TokenStorage.read();
    return _token != null;
  }

  static Map<String, String> _headers({bool json = false}) => {
        'Accept': 'application/json',
        if (json) 'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  static Uri _uri(String endpoint) => Uri.parse('$baseUrl/$endpoint');

  static dynamic _decode(http.Response response) {
    if (response.body.isEmpty) return null;
    try {
      return jsonDecode(response.body);
    } on FormatException {
      return null;
    }
  }

  static dynamic _handle(http.Response response) {
    if (response.statusCode == 401) {
      final hadToken = _token != null;
      _token = null;
      TokenStorage.write(null);
      // Several requests can fail at once; only redirect to login once.
      if (hadToken) onUnauthorized?.call();
      throw ApiException(401, 'Your session has expired. Please sign in again.');
    }
    return _decode(response);
  }

  static Future<void> login(String email, String password) async {
    final response = await http
        .post(
          _uri('login'),
          headers: _headers(json: true),
          body: jsonEncode({
            'email': email,
            'password': password,
            'device_name': 'careclinic-android',
          }),
        )
        .timeout(_timeout);

    final body = _decode(response);

    if (response.statusCode == 200 && body is Map && body['token'] is String) {
      _token = body['token'] as String;
      await TokenStorage.write(_token);
      return;
    }

    if (response.statusCode == 429) {
      throw ApiException(429, 'Too many attempts. Wait a minute and try again.');
    }

    final message = (body is Map && body['message'] is String)
        ? body['message'] as String
        : 'Sign in failed (error ${response.statusCode}).';
    throw ApiException(response.statusCode, message);
  }

  static Future<void> logout() async {
    try {
      await http.post(_uri('logout'), headers: _headers()).timeout(_timeout);
    } catch (_) {
      // Sign out locally even if the server can't be reached.
    }
    _token = null;
    await TokenStorage.write(null);
  }

  static Future<dynamic> get(String endpoint) async {
    final response =
        await http.get(_uri(endpoint), headers: _headers()).timeout(_timeout);
    return _handle(response);
  }

  static Future<dynamic> post(String endpoint, Map<String, dynamic> data) async {
    final response = await http
        .post(_uri(endpoint), headers: _headers(json: true), body: jsonEncode(data))
        .timeout(_timeout);
    return _handle(response);
  }

  static Future<dynamic> put(String endpoint, Map<String, dynamic> data) async {
    final response = await http
        .put(_uri(endpoint), headers: _headers(json: true), body: jsonEncode(data))
        .timeout(_timeout);
    return _handle(response);
  }

  static Future<dynamic> delete(String endpoint) async {
    final response =
        await http.delete(_uri(endpoint), headers: _headers()).timeout(_timeout);
    return _handle(response);
  }
}
