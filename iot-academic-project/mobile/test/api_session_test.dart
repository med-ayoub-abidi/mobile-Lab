import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iot_mobile/services/auth_api.dart';
import 'package:iot_mobile/services/greenhouse_api.dart';
import 'package:iot_mobile/services/session_store.dart';

void main() {
  group('JWT session expiry', () {
    test('expires only when a valid JWT exp claim is in the past', () {
      final now = DateTime.utc(2026, 11, 30);
      final expired = _tokenWithExpiry(
        now.subtract(const Duration(seconds: 1)),
      );
      final active = _tokenWithExpiry(now.add(const Duration(minutes: 5)));

      expect(isTokenExpired(expired, now: now), isTrue);
      expect(isTokenExpired(active, now: now), isFalse);
      expect(isTokenExpired('not-a-jwt', now: now), isFalse);
    });
  });

  group('AuthApi', () {
    test('registers a user with the backend user schema', () async {
      http.Request? captured;
      final api = AuthApi(
        baseUrl: Uri.parse('https://example.test'),
        client: MockClient((request) async {
          captured = request;
          return http.Response('{}', 201);
        }),
      );

      await api.register(
        firstName: 'Green',
        lastName: 'Grower',
        email: 'grower@example.com',
        password: 'safe-test-password',
      );

      expect(captured?.url.path, '/api/users');
      expect(jsonDecode(captured!.body), {
        'fullName': 'Green Grower',
        'email': 'grower@example.com',
        'password': 'safe-test-password',
      });
    });

    test('posts credentials and parses the Symfony JWT response', () async {
      http.Request? captured;
      final api = AuthApi(
        baseUrl: Uri.parse('http://localhost:8000'),
        client: MockClient((request) async {
          captured = request;
          return http.Response(jsonEncode({'token': 'issued.jwt.token'}), 200);
        }),
      );

      final token = await api.login(
        email: 'grower@example.com',
        password: 'safe-test-password',
      );

      expect(token, 'issued.jwt.token');
      expect(captured?.url.path, '/auth');
      expect(jsonDecode(captured!.body), {
        'email': 'grower@example.com',
        'password': 'safe-test-password',
      });
    });

    test('surfaces a network timeout with a user-facing error', () async {
      final api = AuthApi(
        baseUrl: Uri.parse('http://localhost:8000'),
        timeout: const Duration(milliseconds: 1),
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return http.Response('{}', 200);
        }),
      );

      await expectLater(
        api.login(email: 'grower@example.com', password: 'test-password'),
        throwsA(
          isA<LoginException>().having(
            (error) => error.message,
            'message',
            contains('too long'),
          ),
        ),
      );
    });
  });

  group('GreenhouseApi', () {
    test('accepts the API Platform JSON-LD member collection format', () async {
      final api = GreenhouseApi(
        baseUrl: Uri.parse('http://localhost:8000'),
        client: MockClient((request) async {
          if (request.url.path == '/api/sensors') {
            return http.Response(
              jsonEncode({
                'member': [
                  {
                    '@id': '/api/sensors/4',
                    'type': 'temperature',
                    'unit': '°C',
                    'label': 'Greenhouse temperature',
                  },
                ],
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'member': []}), 200);
        }),
      );

      final snapshot = await api.fetchSnapshot();

      expect(snapshot.sensors.single.id, 4);
      expect(snapshot.sensors.single.type, 'temperature');
    });

    test(
      'calls the unauthorized handler on an expired-session response',
      () async {
        var unauthorizedCalls = 0;
        final api = GreenhouseApi(
          baseUrl: Uri.parse('http://localhost:8000'),
          onUnauthorized: () async {
            unauthorizedCalls++;
          },
          client: MockClient((_) async => http.Response('{}', 401)),
        );

        await expectLater(
          api.fetchSnapshot(),
          throwsA(isA<GreenhouseApiException>()),
        );
        expect(unauthorizedCalls, 2);
      },
    );
  });
}

String _tokenWithExpiry(DateTime expiry) {
  final payload = base64Url
      .encode(
        utf8.encode(jsonEncode({'exp': expiry.millisecondsSinceEpoch ~/ 1000})),
      )
      .replaceAll('=', '');
  return 'header.$payload.signature';
}
