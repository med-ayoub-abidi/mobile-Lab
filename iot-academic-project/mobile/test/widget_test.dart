import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iot_mobile/screens/alerts_screen.dart';
import 'package:iot_mobile/screens/control_screen.dart';
import 'package:iot_mobile/screens/devices_screen.dart';
import 'package:iot_mobile/screens/greenhouse_dashboard.dart';
import 'package:iot_mobile/screens/login_screen.dart';
import 'package:iot_mobile/screens/main_navigation.dart';
import 'package:iot_mobile/services/auth_api.dart';
import 'package:iot_mobile/services/greenhouse_api.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('authenticates and forwards the JWT to greenhouse requests', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.method == 'POST' && request.url.path == '/auth') {
        return http.Response(jsonEncode({'token': 'test-jwt'}), 200);
      }
      if (request.method == 'GET' &&
          (request.url.path == '/api/sensors' ||
              request.url.path == '/api/measurements')) {
        return http.Response(jsonEncode({'hydra:member': []}), 200);
      }
      return http.Response('Not found', 404);
    });
    String? authenticatedToken;

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          api: AuthApi(
            baseUrl: Uri.parse('http://localhost:8080'),
            client: client,
          ),
          onAuthenticated: (token) async => authenticatedToken = token,
        ),
      ),
    );

    await tester.enterText(
      find.byKey(const Key('login-email')),
      'grower@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('login-password')),
      'correct-horse-battery',
    );
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();

    expect(authenticatedToken, 'test-jwt');
    final loginRequest = requests.first;
    expect(loginRequest.url.path, '/auth');
    expect(jsonDecode(loginRequest.body), {
      'email': 'grower@example.com',
      'password': 'correct-horse-battery',
    });

    await GreenhouseApi(
      baseUrl: Uri.parse('http://localhost:8080'),
      accessToken: authenticatedToken,
      client: client,
    ).fetchSnapshot();
    final apiRequests = requests.where(
      (request) => request.url.path.startsWith('/api/'),
    );
    expect(apiRequests, isNotEmpty);
    expect(
      apiRequests.every(
        (request) => request.headers['authorization'] == 'Bearer test-jwt',
      ),
      isTrue,
    );
  });

  testWidgets('shows an authentication error for invalid credentials', (
    tester,
  ) async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({'code': 401, 'message': 'Invalid credentials.'}),
        401,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          api: AuthApi(
            baseUrl: Uri.parse('http://localhost:8080'),
            client: client,
          ),
          onAuthenticated: (_) async {},
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const Key('login-email')),
      'grower@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('login-password')),
      'wrong-password',
    );
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Email or password is incorrect.'), findsOneWidget);
  });

  testWidgets('loads latest sensor reading without inventing device state', (
    tester,
  ) async {
    final client = MockClient((request) async {
      if (request.method == 'GET' && request.url.path == '/api/sensors') {
        return http.Response(
          jsonEncode({
            'hydra:member': [
              {
                'id': 1,
                'type': 'temperature',
                'unit': '°C',
                'label': 'Greenhouse temperature',
              },
            ],
          }),
          200,
        );
      }
      if (request.method == 'GET' && request.url.path == '/api/measurements') {
        return http.Response(
          jsonEncode({
            'hydra:member': [
              {
                'sensorId': 1,
                'value': 23.8,
                'measuredAt': '2026-11-25T19:00:00+01:00',
              },
              {
                'sensorId': 1,
                'value': 22.4,
                'measuredAt': '2026-11-25T18:00:00+01:00',
              },
            ],
          }),
          200,
        );
      }
      return http.Response('Not found', 404);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: GreenhouseDashboard(
          api: GreenhouseApi(
            baseUrl: Uri.parse('http://localhost:8080'),
            client: client,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Greenhouse temperature'), findsOneWidget);
    expect(find.text('23.8'), findsOneWidget);
    expect(find.text('22.4'), findsNothing);
  });

  testWidgets(
    'shows backend errors instead of a disconnected empty dashboard',
    (tester) async {
      final client = MockClient((_) async => http.Response('Unavailable', 503));

      await tester.pumpWidget(
        MaterialApp(
          home: GreenhouseDashboard(
            api: GreenhouseApi(
              baseUrl: Uri.parse('http://localhost:8080'),
              client: client,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Could not reach your greenhouse'), findsOneWidget);
      expect(find.text('Backend request failed (HTTP 503).'), findsOneWidget);
    },
  );

  testWidgets('shows connection status and automatically refreshes every 30s', (
    tester,
  ) async {
    var requestCount = 0;
    final client = MockClient((request) async {
      requestCount++;
      if (requestCount > 2) return http.Response('Unavailable', 503);
      return http.Response(jsonEncode({'member': []}), 200);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: GreenhouseDashboard(
          api: GreenhouseApi(
            baseUrl: Uri.parse('http://localhost:8080'),
            client: client,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('My greenhouse'), findsOneWidget);
    expect(find.text('API CONNECTED'), findsOneWidget);
    expect(requestCount, 2);

    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();

    expect(requestCount, 4);
    expect(find.textContaining('Refresh failed'), findsOneWidget);
    expect(find.text('CONNECTION ISSUE'), findsOneWidget);
  });

  testWidgets(
    'control asks confirmation and submits a configurable pump command',
    (tester) async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET' && request.url.path == '/api/commands') {
          return http.Response(
            jsonEncode({
              'member': [
                {
                  'id': 12,
                  'actuator': 'pump',
                  'action': 'off',
                  'status': 'pending',
                  'createdAt': '2026-11-30T00:03:55+00:00',
                },
              ],
            }),
            200,
          );
        }
        if (request.method == 'POST' && request.url.path == '/api/commands') {
          return http.Response('{}', 201);
        }
        return http.Response('Not found', 404);
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ControlScreen(
              api: GreenhouseApi(
                baseUrl: Uri.parse('http://localhost:8080'),
                client: client,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pending'), findsWidgets);

      await tester.tap(find.byType(DropdownButton<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('120 sec').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('pump-control-on')));
      await tester.pumpAndSettle();
      expect(find.text('Send Pump command?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(requests.where((request) => request.method == 'POST'), isEmpty);

      await tester.tap(find.byKey(const Key('pump-control-on')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send command'));
      await tester.pumpAndSettle();

      final commandRequest = requests.singleWhere(
        (request) => request.method == 'POST',
      );
      expect(jsonDecode(commandRequest.body), {
        'actuator': 'pump',
        'action': 'on',
        'durationSeconds': 120,
      });
      expect(find.text('Pump on command submitted'), findsOneWidget);
      expect(find.text('Pending'), findsWidgets);
    },
  );

  testWidgets('main navigation exposes five destinations and preserves tabs', (
    tester,
  ) async {
    final client = MockClient(
      (_) async => http.Response(jsonEncode({'member': []}), 200),
    );
    var selectedTheme = ThemeMode.system;

    await tester.pumpWidget(
      MaterialApp(
        home: MainNavigation(
          api: GreenhouseApi(
            baseUrl: Uri.parse('http://localhost:8080'),
            client: client,
          ),
          onSignOut: () async {},
          userEmail: 'grower@example.com',
          apiBaseUrl: 'http://localhost:8080',
          themeMode: ThemeMode.system,
          onThemeModeChanged: (mode) => selectedTheme = mode,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Statistics'), findsOneWidget);
    expect(find.text('Control'), findsOneWidget);
    expect(find.text('Alerts'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);

    await tester.tap(find.text('Alerts'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('No conditions currently match'),
      findsOneWidget,
    );

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Account and app settings.'), findsOneWidget);
    expect(find.text('grower@example.com'), findsOneWidget);
    expect(find.textContaining('http://localhost:8080'), findsOneWidget);
    expect(find.textContaining('No notification endpoint'), findsOneWidget);

    await tester.tap(find.byType(DropdownButton<ThemeMode>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark').last);
    await tester.pumpAndSettle();
    expect(selectedTheme, ThemeMode.dark);
  });

  testWidgets('devices screen displays only safe device and sensor fields', (
    tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/devices') {
        return http.Response(
          jsonEncode({
            'member': [
              {
                'id': 5,
                'name': 'West greenhouse hub',
                'location': 'West bay',
                'isActive': false,
                'lastSeenAt': '2026-11-30T00:03:55+00:00',
                'apiTokenHash': 'must-never-be-shown',
              },
            ],
          }),
          200,
        );
      }
      if (request.url.path == '/api/sensors') {
        return http.Response(
          jsonEncode({
            'member': [
              {
                'id': 4,
                'type': 'temperature',
                'unit': '°C',
                'label': 'Greenhouse temperature',
              },
            ],
          }),
          200,
        );
      }
      if (request.url.path == '/api/measurements') {
        return http.Response(
          jsonEncode({
            'member': [
              {
                'id': 1,
                'sensorId': 4,
                'value': 23.8,
                'measuredAt': '2026-11-30T00:03:55+00:00',
              },
            ],
          }),
          200,
        );
      }
      return http.Response(jsonEncode({'member': []}), 200);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: DevicesScreen(
          api: GreenhouseApi(
            baseUrl: Uri.parse('http://localhost:8080'),
            client: client,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('West greenhouse hub'), findsOneWidget);
    expect(find.text('Device #5 · West bay'), findsOneWidget);
    expect(find.text('Disabled'), findsOneWidget);
    expect(find.text('Greenhouse temperature'), findsOneWidget);
    expect(find.text('23.8 °C'), findsOneWidget);
    expect(find.textContaining('device-to-sensor association'), findsOneWidget);
    expect(find.text('must-never-be-shown'), findsNothing);
  });

  testWidgets('alerts are evaluated from real readings and backend status', (
    tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/sensors') {
        return http.Response(
          jsonEncode({
            'member': [
              {'id': 1, 'type': 'temperature', 'unit': '°C', 'label': 'Air'},
              {'id': 2, 'type': 'soil_moisture', 'unit': '%', 'label': 'Soil'},
              {
                'id': 3,
                'type': 'temperature',
                'unit': '°F',
                'label': 'Unconverted Fahrenheit sensor',
              },
            ],
          }),
          200,
        );
      }
      if (request.url.path == '/api/measurements') {
        return http.Response(
          jsonEncode({
            'member': [
              {
                'id': 1,
                'sensorId': 1,
                'value': 36.5,
                'measuredAt': '2026-11-30T00:03:55+00:00',
              },
              {
                'id': 2,
                'sensorId': 2,
                'value': 9,
                'measuredAt': '2026-11-30T00:04:55+00:00',
              },
              {
                'id': 3,
                'sensorId': 3,
                'value': 105,
                'measuredAt': '2026-11-30T00:05:55+00:00',
              },
            ],
          }),
          200,
        );
      }
      if (request.url.path == '/api/commands') {
        return http.Response(
          jsonEncode({
            'member': [
              {
                'id': 8,
                'actuator': 'pump',
                'action': 'on',
                'status': 'failed',
                'createdAt': '2026-11-30T00:03:55+00:00',
              },
            ],
          }),
          200,
        );
      }
      if (request.url.path == '/api/devices') {
        return http.Response(
          jsonEncode({
            'member': [
              {'id': 5, 'name': 'Irrigation hub', 'isActive': false},
            ],
          }),
          200,
        );
      }
      return http.Response(jsonEncode({'member': []}), 200);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AlertsScreen(
            api: GreenhouseApi(
              baseUrl: Uri.parse('http://localhost:8080'),
              client: client,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('High temperature'), findsOneWidget);
    expect(find.text('Low soil moisture'), findsOneWidget);
    expect(find.text('Device disabled'), findsOneWidget);
    expect(find.text('Actuator command failed'), findsOneWidget);
    expect(find.text('Air is 36.5 °C (rule: above 35 °C).'), findsOneWidget);
    expect(find.text('Soil is 9.0% (rule: below 20%).'), findsOneWidget);
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iot_mobile/core/api_client.dart';
import 'package:iot_mobile/core/session.dart';
import 'package:iot_mobile/main.dart';

void main() {
  testWidgets('displays the login screen when signed out', (tester) async {
    final api = ApiClient(baseUrl: 'http://localhost:8080');
    addTearDown(api.close);

    await tester.pumpWidget(IotApp(api: api, session: AppSession()));

    expect(find.text('IoT Lab'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(3));
  });

  testWidgets('a successful login opens the dashboard', (tester) async {
    final client = MockClient((request) async {
      if (request.url.path == '/auth') {
        return http.Response(
          '{"token":"jwt-token"}',
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }
      return http.Response(
        '{"hydra:member":[],"hydra:totalItems":0}',
        200,
        headers: <String, String>{'content-type': 'application/json'},
      );
    });
    final session = AppSession();
    final api = ApiClient(
      client: client,
      baseUrl: 'http://localhost:8080',
      tokenProvider: () => session.token,
    );
    addTearDown(api.close);

    await tester.pumpWidget(IotApp(api: api, session: session));
    await tester.enterText(find.byType(TextFormField).at(1), 'user@lab.fr');
    await tester.enterText(find.byType(TextFormField).at(2), 'secret');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();

    expect(session.isAuthenticated, isTrue);
    expect(find.text('Tableau de bord'), findsOneWidget);
    expect(find.text('Vue d’ensemble'), findsOneWidget);
  });
}
