import 'package:material_ui/material_ui.dart';

import '../models/greenhouse_device.dart';
import '../models/greenhouse_snapshot.dart';
import '../services/greenhouse_api.dart';
import '../core/api_client.dart';
import '../data/models.dart';
import '../widgets/status_views.dart';

class DevicesScreen extends StatefulWidget {
  const DevicesScreen({super.key, required this.api});

  final GreenhouseApi api;
  final ApiClient api;

  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  List<GreenhouseDevice> _devices = [];
  GreenhouseSnapshot? _snapshot;
  Object? _error;
  bool _isLoading = true;
  late Future<ApiCollection<DeviceInfo>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      late List<GreenhouseDevice> devices;
      late GreenhouseSnapshot snapshot;
      await Future.wait([
        widget.api.fetchDevices().then((value) => devices = value),
        widget.api.fetchSnapshot().then((value) => snapshot = value),
      ]);
      if (!mounted) return;
      setState(() {
        _devices = devices;
        _snapshot = snapshot;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Devices & sensors')),
      body: _isLoading && _snapshot == null
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _snapshot == null
          ? _LoadError(
              message: 'Could not load devices: $_error',
              onRetry: _load,
            )
          : RefreshIndicator(
              color: colors.primary,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: [
                  Text(
                    'Registered devices',
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_devices.isEmpty)
                    const _EmptySection(
                      message: 'No devices are registered in the backend yet.',
                    )
                  else
                    for (final device in _devices) ...[
                      _DeviceCard(device: device),
                      const SizedBox(height: 9),
                    ],
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Some information may be out of date: $_error',
                        style: TextStyle(color: colors.error, fontSize: 12),
                      ),
                    ),
                  const SizedBox(height: 24),
                  Text(
                    'Sensor registry',
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'The API does not expose a device-to-sensor association, so these registries are shown separately.',
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_snapshot?.sensors.isEmpty ?? true)
                    const _EmptySection(
                      message: 'No sensors are registered in the backend yet.',
                    )
                  else
                    for (final sensor in _snapshot!.sensors) ...[
                      _SensorRow(
                        sensor: sensor,
                        reading: _snapshot!.latestReadingFor(sensor),
                      ),
                      const SizedBox(height: 9),
                    ],
                ],
              ),
            ),
    );
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({required this.device});

  final GreenhouseDevice device;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final status = switch (device.isActive) {
      true => 'Active',
      false => 'Disabled',
      null => 'Status unavailable',
    };
    final statusColor = device.isActive == false
        ? colors.error
        : colors.primary;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: colors.primaryContainer,
            foregroundColor: colors.onPrimaryContainer,
            child: const Icon(Icons.router_rounded),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  device.name,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Device #${device.id}'
                  '${device.location == null ? '' : ' · ${device.location}'}',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
                if (device.lastSeenAt != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Last seen ${_formatDate(device.lastSeenAt!)}',
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: 10,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            status,
            style: TextStyle(
              color: statusColor,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SensorRow extends StatelessWidget {
  const _SensorRow({required this.sensor, required this.reading});

  final GreenhouseSensor sensor;
  final SensorMeasurement? reading;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final title = sensor.label?.trim().isNotEmpty == true
        ? sensor.label!
        : sensor.type
              .split(RegExp(r'[_\s]+'))
              .where((part) => part.isNotEmpty)
              .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
              .join(' ');
    final value = reading == null
        ? 'No measurement'
        : '${_formatValue(reading!.value)} ${sensor.unit}';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.sensors_rounded, color: colors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Sensor #${sensor.id} · ${sensor.type}',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptySection extends StatelessWidget {
  const _EmptySection({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        style: TextStyle(
          color: colors.onSurfaceVariant,
          fontSize: 12,
          height: 1.4,
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, color: colors.error, size: 32),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: () => onRetry(),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatValue(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(1);

String _formatDate(DateTime date) {
  final local = date.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.day}/${local.month}/${local.year} $hour:$minute';
}
    _future = widget.api.fetchDevices();
  }

  void _refresh() {
    final future = widget.api.fetchDevices();
    setState(() {
      _future = future;
    });
  }

  Future<void> _reload() async {
    _refresh();
    try {
      await _future;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ApiCollection<DeviceInfo>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingView();
        }
        if (snapshot.hasError) {
          return ErrorView(
            message: apiErrorMessage(snapshot.error),
            onRetry: _refresh,
          );
        }
        final data = snapshot.data;
        if (data == null || data.isEmpty) {
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              children: const <Widget>[
                EmptyView(message: 'Aucun appareil enregistré.'),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: data.items.length,
            separatorBuilder: (context, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final device = data.items[index];
              return Card(
                child: ListTile(
                  leading: Icon(
                    Icons.router,
                    color: device.isActive ? Colors.indigo : Colors.grey,
                  ),
                  title: Text(device.name),
                  subtitle: Text(
                    <String?>[
                      device.location ?? 'Emplacement inconnu',
                      device.lastSeenAt == null
                          ? 'Jamais vu'
                          : 'Vu le ${device.lastSeenAt!.toLocal().toString().substring(0, 16)}',
                    ].join(' • '),
                  ),
                  trailing: Chip(
                    label: Text(device.isActive ? 'Actif' : 'Inactif'),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
