import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class AuthApi {
  AuthApi({
    required this.baseUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  final Uri baseUrl;
  final http.Client _client;
  final Duration timeout;

  Future<String> login({
    required String email,
    required String password,
  }) async {
    late final http.Response response;
    try {
      response = await _client
          .post(
            baseUrl.resolve('/auth'),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'email': email, 'password': password}),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const LoginException(
        'The server took too long to respond. Check your connection and try again.',
      );
    } on SocketException {
      throw const LoginException(
        'Could not connect to the server. Check your network and API address.',
      );
    } on http.ClientException {
      throw const LoginException(
        'Could not connect to the server. Check your network and API address.',
      );
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const LoginException('Email or password is incorrect.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw LoginException(
        'Unable to sign in right now (HTTP ${response.statusCode}).',
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const LoginException(
        'The server returned an invalid login response.',
      );
    }

    if (decoded is Map<String, dynamic> &&
        decoded['token'] is String &&
        (decoded['token'] as String).isNotEmpty) {
      return decoded['token'] as String;
    }
    throw const LoginException('The server did not return an access token.');
  }

  Future<void> register({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  }) async {
    late final http.Response response;
    try {
      response = await _client
          .post(
            baseUrl.resolve('/api/users'),
            headers: const {
              'Accept': 'application/ld+json, application/json',
              'Content-Type': 'application/ld+json',
            },
            body: jsonEncode({
              'fullName': '$firstName $lastName',
              'email': email,
              'password': password,
            }),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const RegistrationException('The server took too long to respond.');
    } on SocketException {
      throw const RegistrationException('Could not connect to the server.');
    } on http.ClientException {
      throw const RegistrationException('Could not connect to the server.');
    }

    if (response.statusCode == 409) {
      throw const RegistrationException('This email is already registered.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw RegistrationException(
        'Unable to create the account (HTTP ${response.statusCode}).',
      );
    }
  }
}

class LoginException implements Exception {
  const LoginException(this.message);

  final String message;

  @override
  String toString() => message;
}

class RegistrationException implements Exception {
  const RegistrationException(this.message);

  final String message;

  @override
  String toString() => message;
}
