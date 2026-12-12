class GreenhouseDevice {
  const GreenhouseDevice({
    required this.id,
    required this.name,
    required this.isActive,
    this.location,
    this.lastSeenAt,
  });

  final int id;
  final String name;
  final bool? isActive;
  final String? location;
  final DateTime? lastSeenAt;

  factory GreenhouseDevice.fromJson(Map<String, dynamic> json) {
    final id = _readDeviceId(json);
    final name = json['name'];
    final isActive = json['isActive'];
    final location = json['location'];
    final lastSeenAt = json['lastSeenAt'];

    if (id == null || name is! String) {
      throw const FormatException('Device response has invalid fields.');
    }

    return GreenhouseDevice(
      id: id,
      name: name,
      isActive: isActive is bool ? isActive : null,
      location: location is String ? location : null,
      lastSeenAt: lastSeenAt is String ? DateTime.tryParse(lastSeenAt) : null,
    );
  }
}

int? _readDeviceId(Map<String, dynamic> json) {
  final id = json['id'];
  if (id is int) return id;
  if (id is String) return int.tryParse(id);

  final iri = json['@id'];
  if (iri is String) return int.tryParse(iri.split('/').last);
  return null;
}
