class ApiCollection<T> {
  const ApiCollection(this.items, {this.total = 0});

  final List<T> items;
  final int total;

  bool get isEmpty => items.isEmpty;
}

int _idFrom(Map<String, dynamic> json) {
  final id = json['id'];
  if (id is int) {
    return id;
  }
  if (id is num) {
    return id.toInt();
  }
  final iri = json['@id'];
  if (iri is String) {
    return int.tryParse(iri.split('/').last) ?? 0;
  }
  return 0;
}

DateTime? _date(dynamic value) =>
    value is String ? DateTime.tryParse(value) : null;

class DeviceInfo {
  const DeviceInfo({
    required this.id,
    required this.name,
    required this.isActive,
    this.location,
    this.lastSeenAt,
  });

  factory DeviceInfo.fromJson(Map<String, dynamic> json) {
    final id = _idFrom(json);
    return DeviceInfo(
      id: id,
      name: (json['name'] as String?) ?? 'Appareil #$id',
      isActive: (json['isActive'] as bool?) ?? false,
      location: json['location'] as String?,
      lastSeenAt: _date(json['lastSeenAt']),
    );
  }

  final int id;
  final String name;
  final bool isActive;
  final String? location;
  final DateTime? lastSeenAt;
}

class SensorInfo {
  const SensorInfo({
    required this.id,
    required this.type,
    required this.unit,
    this.label,
  });

  factory SensorInfo.fromJson(Map<String, dynamic> json) => SensorInfo(
        id: _idFrom(json),
        type: (json['type'] as String?) ?? 'Inconnu',
        unit: (json['unit'] as String?) ?? '',
        label: json['label'] as String?,
      );

  final int id;
  final String type;
  final String unit;
  final String? label;
}

class CommandInfo {
  const CommandInfo({
    required this.id,
    required this.actuator,
    required this.action,
    required this.status,
    this.durationSeconds,
    this.createdAt,
  });

  factory CommandInfo.fromJson(Map<String, dynamic> json) => CommandInfo(
        id: _idFrom(json),
        actuator: (json['actuator'] as String?) ?? 'Inconnu',
        action: (json['action'] as String?) ?? 'inconnue',
        status: (json['status'] as String?) ?? 'pending',
        durationSeconds: (json['durationSeconds'] as num?)?.toInt(),
        createdAt: _date(json['createdAt']),
      );

  final int id;
  final String actuator;
  final String action;
  final String status;
  final int? durationSeconds;
  final DateTime? createdAt;
}
