import 'dart:convert';

import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:http/http.dart' as http;

import '../data/models.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

String apiErrorMessage(Object? error) =>
    error is ApiException ? error.message : 'Une erreur inattendue est survenue.';

class ApiClient {
  ApiClient({
    http.Client? client,
    required String baseUrl,
    this.tokenProvider,
    this.onUnauthorized,
  })  : _client = client ?? http.Client(),
        _baseUrl = _normalize(baseUrl);

  final http.Client _client;
  final String? Function()? tokenProvider;
  final VoidCallback? onUnauthorized;
  String _baseUrl;

  String get baseUrl => _baseUrl;

  set baseUrl(String value) => _baseUrl = _normalize(value);

  static String _normalize(String value) {
    var url = value.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return url;
  }

  void close() => _client.close();

  Map<String, String> _headers({required bool authenticated}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (authenticated) {
      final token = tokenProvider?.call();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
  }) async {
    final uri = Uri.parse('$_baseUrl$path');
    final headers = _headers(authenticated: authenticated);
    final encodedBody = body == null ? null : jsonEncode(body);

    late final http.Response response;
    try {
      if (method == 'GET') {
        response = await _client.get(uri, headers: headers);
      } else if (method == 'POST') {
        response = await _client.post(uri, headers: headers, body: encodedBody);
      } else {
        throw ArgumentError.value(method, 'method', 'Méthode non supportée');
      }
    } on ApiException {
      rethrow;
    } catch (error) {
      throw ApiException('Impossible de joindre $_baseUrl : $error');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (response.statusCode == 401 && authenticated) {
        onUnauthorized?.call();
      }
      throw ApiException(
        authenticated && response.statusCode == 401
            ? 'Session expirée, reconnectez-vous.'
            : _errorMessage(response),
        statusCode: response.statusCode,
      );
    }
    if (response.body.isEmpty) {
      return <String, dynamic>{};
    }
    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw ApiException(
        'Réponse JSON invalide du serveur.',
        statusCode: response.statusCode,
      );
    }
  }

  String _errorMessage(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        for (final key in <String>[
          'hydra:description',
          'detail',
          'message',
          'errorDescription',
        ]) {
          final value = decoded[key];
          if (value is String && value.isNotEmpty) {
            return value;
          }
        }
      }
    } on FormatException {
      return 'Réponse inattendue du serveur (${response.statusCode}).';
    }
    switch (response.statusCode) {
      case 401:
        return 'Identifiants invalides.';
      case 403:
        return 'Accès refusé.';
      case 404:
        return 'Route introuvable : vérifiez les routes de l’API.';
      case 500:
        return 'Erreur interne du serveur.';
      default:
        return 'Erreur ${response.statusCode} du serveur.';
    }
  }

  Future<({List<Map<String, dynamic>> items, int total})> _fetchCollection(
    String path,
  ) async {
    final data = await _request('GET', path);
    final List<dynamic> raw;
    var total = 0;

    if (data is List) {
      raw = data;
      total = data.length;
    } else if (data is Map) {
      final members = data['hydra:member'] ?? data['member'] ?? data['items'];
      raw = members is List ? members : const <dynamic>[];
      final count = data['hydra:totalItems'] ?? data['totalItems'];
      total = count is int ? count : raw.length;
    } else {
      raw = const <dynamic>[];
    }

    return (
      items: raw.whereType<Map<String, dynamic>>().toList(),
      total: total,
    );
  }

  Future<String> login({
    required String email,
    required String password,
  }) async {
    final data = await _request(
      'POST',
      '/auth',
      body: <String, dynamic>{'email': email, 'password': password},
      authenticated: false,
    );
    if (data is! Map || data['token'] is! String) {
      throw const ApiException('Jeton manquant dans la réponse de connexion.');
    }
    return data['token'] as String;
  }

  Future<ApiCollection<DeviceInfo>> fetchDevices() async {
    final result = await _fetchCollection('/api/devices');
    return ApiCollection(
      result.items.map(DeviceInfo.fromJson).toList(),
      total: result.total,
    );
  }

  Future<ApiCollection<SensorInfo>> fetchSensors() async {
    final result = await _fetchCollection('/api/sensors');
    return ApiCollection(
      result.items.map(SensorInfo.fromJson).toList(),
      total: result.total,
    );
  }

  Future<ApiCollection<CommandInfo>> fetchCommands() async {
    final result = await _fetchCollection('/api/commands');
    return ApiCollection(
      result.items.map(CommandInfo.fromJson).toList(),
      total: result.total,
    );
  }

  Future<CommandInfo> createCommand({
    required String actuator,
    required String action,
    int? durationSeconds,
  }) async {
    final body = <String, dynamic>{
      'actuator': actuator,
      'action': action,
    };
    if (durationSeconds != null) {
      body['durationSeconds'] = durationSeconds;
    }
    final data = await _request('POST', '/api/commands', body: body);
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Réponse invalide après création de commande.');
    }
    return CommandInfo.fromJson(data);
  }
}
