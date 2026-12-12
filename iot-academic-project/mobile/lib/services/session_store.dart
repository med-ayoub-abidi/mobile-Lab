import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class SessionStore {
  Future<String?> readToken();
  Future<void> saveToken(String token);
  Future<void> clear();
}

class SecureSessionStore implements SessionStore {
  SecureSessionStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'greenhouse_access_token';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> readToken() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) return null;
    if (isTokenExpired(token)) {
      await clear();
      return null;
    }
    return token;
  }

  @override
  Future<void> saveToken(String token) =>
      _storage.write(key: _tokenKey, value: token);

  @override
  Future<void> clear() => _storage.delete(key: _tokenKey);
}

bool isTokenExpired(String token, {DateTime? now}) {
  final parts = token.split('.');
  if (parts.length != 3) return false;

  try {
    final payload = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    if (payload is! Map<String, dynamic> || payload['exp'] is! num) {
      return false;
    }
    final expiration = DateTime.fromMillisecondsSinceEpoch(
      (payload['exp'] as num).toInt() * 1000,
    );
    return !expiration.isAfter(now ?? DateTime.now());
  } on FormatException {
    return false;
  }
}
