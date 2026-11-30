import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iot_mobile/core/api_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ApiClient', () {
    test('login sends credentials and returns the JWT', () async {
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/auth');
        expect(
          jsonDecode(request.body),
          <String, dynamic>{'email': 'user@lab.fr', 'password': 'secret'},
        );
        return http.Response(
          '{"token":"jwt-token"}',
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      });
      final api = ApiClient(client: client, baseUrl: 'http://localhost:8080/');

      final token = await api.login(email: 'user@lab.fr', password: 'secret');

      expect(token, 'jwt-token');
      expect(api.baseUrl, 'http://localhost:8080');
    });

    test('collections accept API Platform JSON-LD and send the bearer token',
        () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/devices');
        expect(request.headers['Authorization'], 'Bearer jwt-token');
        return http.Response(
          '{"hydra:member":[{"@id":"/api/devices/3","name":"ESP32",'
          '"location":"Labo","isActive":true}],"hydra:totalItems":4}',
          200,
          headers: <String, String>{'content-type': 'application/ld+json'},
        );
      });
      final api = ApiClient(
        client: client,
        baseUrl: 'http://localhost:8080',
        tokenProvider: () => 'jwt-token',
      );

      final devices = await api.fetchDevices();

      expect(devices.total, 4);
      expect(devices.items, hasLength(1));
      expect(devices.items.single.id, 3);
      expect(devices.items.single.name, 'ESP32');
      expect(devices.items.single.isActive, isTrue);
    });

    test('maps API Platform error descriptions to ApiException', () async {
      final client = MockClient(
        (_) async => http.Response(
          '{"hydra:description":"Accès refusé."}',
          403,
          headers: <String, String>{'content-type': 'application/ld+json'},
        ),
      );
      final api = ApiClient(client: client, baseUrl: 'http://localhost:8080');

      expect(
        api.fetchSensors,
        throwsA(
          isA<ApiException>()
              .having((error) => error.message, 'message', 'Accès refusé.')
              .having((error) => error.statusCode, 'statusCode', 403),
        ),
      );
    });

    test('createCommand posts the expected payload', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/commands');
        expect(
          jsonDecode(request.body),
          <String, dynamic>{
            'actuator': 'led',
            'action': 'on',
            'durationSeconds': 5,
          },
        );
        return http.Response(
          '{"id":7,"actuator":"led","action":"on","status":"pending"}',
          201,
          headers: <String, String>{'content-type': 'application/ld+json'},
        );
      });
      final api = ApiClient(client: client, baseUrl: 'http://localhost:8080');

      final command = await api.createCommand(
        actuator: 'led',
        action: 'on',
        durationSeconds: 5,
      );

      expect(command.id, 7);
      expect(command.status, 'pending');
    });
  });
}
