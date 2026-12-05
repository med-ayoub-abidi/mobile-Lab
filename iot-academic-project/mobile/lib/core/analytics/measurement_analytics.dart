import '../../models/greenhouse_snapshot.dart';

enum MeasurementRange {
  day('24 hours', Duration(hours: 24)),
  week('7 days', Duration(days: 7)),
  month('30 days', Duration(days: 30));

  const MeasurementRange(this.label, this.duration);

  final String label;
  final Duration duration;
}

class MeasurementAnalytics {
  const MeasurementAnalytics({
    required this.readings,
    required this.minimum,
    required this.maximum,
    required this.average,
  });

  final List<SensorMeasurement> readings;
  final double? minimum;
  final double? maximum;
  final double? average;

  factory MeasurementAnalytics.calculate({
    required List<SensorMeasurement> measurements,
    required int sensorId,
    required MeasurementRange range,
    DateTime? now,
  }) {
    final end = now ?? DateTime.now();
    final start = end.subtract(range.duration);
    final readings =
        measurements
            .where(
              (measurement) =>
                  measurement.sensorId == sensorId &&
                  !measurement.measuredAt.isBefore(start) &&
                  !measurement.measuredAt.isAfter(end),
            )
            .toList()
          ..sort((a, b) => a.measuredAt.compareTo(b.measuredAt));

    if (readings.isEmpty) {
      return const MeasurementAnalytics(
        readings: [],
        minimum: null,
        maximum: null,
        average: null,
      );
    }

    var minimum = readings.first.value;
    var maximum = minimum;
    var total = 0.0;
    for (final reading in readings) {
      if (reading.value < minimum) minimum = reading.value;
      if (reading.value > maximum) maximum = reading.value;
      total += reading.value;
    }

    return MeasurementAnalytics(
      readings: List.unmodifiable(readings),
      minimum: minimum,
      maximum: maximum,
      average: total / readings.length,
    );
  }
}
