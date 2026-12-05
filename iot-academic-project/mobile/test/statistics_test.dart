import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iot_mobile/core/analytics/measurement_analytics.dart';
import 'package:iot_mobile/models/greenhouse_snapshot.dart';
import 'package:iot_mobile/screens/statistics_screen.dart';
import 'package:iot_mobile/services/greenhouse_api.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final now = DateTime.utc(2026, 11, 30, 12);
  final measurements = [
    SensorMeasurement(
      sensorId: 1,
      value: 20,
      measuredAt: now.subtract(const Duration(days: 20)),
    ),
    SensorMeasurement(
      sensorId: 1,
      value: 22,
      measuredAt: now.subtract(const Duration(days: 6)),
    ),
    SensorMeasurement(
      sensorId: 1,
      value: 26,
      measuredAt: now.subtract(const Duration(days: 1, seconds: 1)),
    ),
    SensorMeasurement(
      sensorId: 2,
      value: 80,
      measuredAt: now.subtract(const Duration(hours: 1)),
    ),
  ];

  test('aggregates only the selected sensor and time window', () {
    final week = MeasurementAnalytics.calculate(
      measurements: measurements,
      sensorId: 1,
      range: MeasurementRange.week,
      now: now,
    );

    expect(week.readings.map((reading) => reading.value), [22, 26]);
    expect(week.minimum, 22);
    expect(week.maximum, 26);
    expect(week.average, 24);
  });

  test('returns empty summary when no real measurements match the range', () {
    final result = MeasurementAnalytics.calculate(
      measurements: measurements,
      sensorId: 1,
      range: MeasurementRange.day,
      now: now,
    );

    expect(result.readings, isEmpty);
    expect(result.minimum, isNull);
    expect(result.average, isNull);
    expect(result.maximum, isNull);
  });

  testWidgets('statistics screen filters history and responds to chart taps', (
    tester,
  ) async {
    final snapshot = GreenhouseSnapshot(
      sensors: const [
        GreenhouseSensor(
          id: 1,
          type: 'temperature',
          unit: '°C',
          label: 'Greenhouse temperature',
        ),
      ],
      measurements: measurements,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: StatisticsScreen(
          snapshot: snapshot,
          now: now,
          onRefresh: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('7 days'));
    await tester.pumpAndSettle();
    expect(find.text('2 readings'), findsOneWidget);
    expect(find.text('24 °C'), findsOneWidget);

    final chartRect = tester.getRect(
      find.byKey(const Key('measurement-chart')),
    );
    await tester.tapAt(Offset(chartRect.left + 8, chartRect.center.dy));
    await tester.pumpAndSettle();
    expect(find.textContaining('22 °C'), findsWidgets);
  });

  test(
    'retrieves later API Platform pages until readings predate the range',
    () async {
      final requestedUris = <Uri>[];
      final api = GreenhouseApi(
        baseUrl: Uri.parse('http://localhost:8000'),
        client: MockClient((request) async {
          requestedUris.add(request.url);
          if (request.url.path == '/api/sensors') {
            return http.Response(jsonEncode({'member': []}), 200);
          }
          if (request.url.queryParameters['page'] == '2') {
            return http.Response(
              jsonEncode({
                'member': [
                  {
                    'sensorId': 1,
                    'value': 18,
                    'measuredAt': '2026-11-10T12:00:00Z',
                  },
                ],
                'view': {'@id': '/api/measurements?page=2'},
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'member': [
                {
                  'sensorId': 1,
                  'value': 22,
                  'measuredAt': '2026-11-29T12:00:00Z',
                },
              ],
              'view': {'next': '/api/measurements?page=2'},
            }),
            200,
          );
        }),
      );

      final snapshot = await api.fetchSnapshot(
        measurementsSince: DateTime.utc(2026, 11, 23),
      );

      expect(snapshot.measurements.map((reading) => reading.value), [22]);
      expect(
        requestedUris.where((uri) => uri.path == '/api/measurements').length,
        2,
      );
    },
  );
}
