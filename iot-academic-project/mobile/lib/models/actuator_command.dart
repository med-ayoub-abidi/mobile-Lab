class ActuatorCommand {
  const ActuatorCommand({
    required this.id,
    required this.actuator,
    required this.action,
    required this.status,
    required this.createdAt,
    this.deviceId,
    this.durationSeconds,
    this.executedAt,
  });

  final int id;
  final String actuator;
  final String action;
  final String status;
  final DateTime createdAt;
  final int? deviceId;
  final int? durationSeconds;
  final DateTime? executedAt;

  factory ActuatorCommand.fromJson(Map<String, dynamic> json) {
    final id = _readId(json);
    final actuator = json['actuator'];
    final action = json['action'];
    final status = json['status'];
    final createdAt = json['createdAt'];
    final duration = json['durationSeconds'];
    final executedAt = json['executedAt'];
    final deviceId = _readDeviceId(json['device']);

    if (id == null ||
        actuator is! String ||
        action is! String ||
        status is! String ||
        createdAt is! String) {
      throw const FormatException('Command response has invalid fields.');
    }

    return ActuatorCommand(
      id: id,
      actuator: actuator,
      action: action,
      status: status,
      createdAt: DateTime.parse(createdAt),
      deviceId: deviceId,
      durationSeconds: duration is num ? duration.toInt() : null,
      executedAt: executedAt is String ? DateTime.parse(executedAt) : null,
    );
  }
}

int? _readId(Map<String, dynamic> json) {
  final id = json['id'];
  if (id is int) return id;
  if (id is String) return int.tryParse(id);

  final iri = json['@id'];
  if (iri is String) return int.tryParse(iri.split('/').last);
  return null;
}

int? _readDeviceId(Object? value) {
  if (value is int) return value;
  if (value is String) return int.tryParse(value.split('/').last);
  if (value is Map<String, dynamic>) {
    final id = value['id'];
    if (id is int) return id;
    if (id is String) return int.tryParse(id);
  }
  return null;
}
