import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
