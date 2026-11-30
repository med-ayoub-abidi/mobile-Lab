class GreenhouseSensor {
  const GreenhouseSensor({
    required this.id,
    required this.type,
    required this.unit,
    this.label,
  });

  final int id;
  final String type;
  final String unit;
  final String? label;

  factory GreenhouseSensor.fromJson(Map<String, dynamic> json) {
    final id = _readId(json);
    if (id == null) {
      throw const FormatException('Sensor response is missing an id.');
    }

    return GreenhouseSensor(
      id: id,
      type: json['type'] as String? ?? 'sensor',
      unit: json['unit'] as String? ?? '',
      label: json['label'] as String?,
    );
  }
}

class SensorMeasurement {
  const SensorMeasurement({
    required this.sensorId,
    required this.value,
    required this.measuredAt,
  });

  final int sensorId;
  final double value;
  final DateTime measuredAt;

  factory SensorMeasurement.fromJson(Map<String, dynamic> json) {
    final sensorId = _readInt(json['sensorId']);
    final value = json['value'];
    final measuredAt = json['measuredAt'];

    if (sensorId == null || value is! num || measuredAt is! String) {
      throw const FormatException('Measurement response has invalid fields.');
    }

    return SensorMeasurement(
      sensorId: sensorId,
      value: value.toDouble(),
      measuredAt: DateTime.parse(measuredAt),
    );
  }
}

class GreenhouseSnapshot {
  const GreenhouseSnapshot({required this.sensors, required this.measurements});

  final List<GreenhouseSensor> sensors;
  final List<SensorMeasurement> measurements;

  SensorMeasurement? latestReadingFor(GreenhouseSensor sensor) {
    SensorMeasurement? latest;
    for (final measurement in measurements) {
      if (measurement.sensorId != sensor.id) continue;
      if (latest == null || measurement.measuredAt.isAfter(latest.measuredAt)) {
        latest = measurement;
      }
    }
    return latest;
  }
}

int? _readId(Map<String, dynamic> json) {
  final id = _readInt(json['id']);
  if (id != null) return id;

  final iri = json['@id'];
  if (iri is String) {
    return int.tryParse(iri.split('/').last);
  }
  return null;
}

int? _readInt(Object? value) {
  if (value is int) return value;
  if (value is String) return int.tryParse(value);
  return null;
}
