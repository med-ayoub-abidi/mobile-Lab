import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../data/models.dart';
import '../widgets/status_views.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _Snapshot {
  const _Snapshot({
    required this.devices,
    required this.sensors,
    required this.commands,
  });

  final ApiCollection<DeviceInfo> devices;
  final ApiCollection<SensorInfo> sensors;
  final ApiCollection<CommandInfo> commands;
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<_Snapshot> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_Snapshot> _load() async {
    final devices = await widget.api.fetchDevices();
    final sensors = await widget.api.fetchSensors();
    final commands = await widget.api.fetchCommands();
    return _Snapshot(devices: devices, sensors: sensors, commands: commands);
  }

  void _refresh() {
    final future = _load();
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
    return FutureBuilder<_Snapshot>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingView(message: 'Chargement du tableau de bord…');
        }
        if (snapshot.hasError) {
          return ErrorView(
            message: apiErrorMessage(snapshot.error),
            onRetry: _refresh,
          );
        }
        final data = snapshot.data;
        if (data == null) {
          return const EmptyView(message: 'Aucune donnée disponible.');
        }

        final activeDevices = data.devices.items.where((d) => d.isActive).length;
        final pendingCommands =
            data.commands.items.where((c) => c.status == 'pending').length;

        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              Text(
                'Vue d’ensemble',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  _MetricCard(
                    icon: Icons.router_outlined,
                    label: 'Appareils',
                    value: '${data.devices.total}',
                    color: Colors.indigo,
                  ),
                  const SizedBox(width: 8),
                  _MetricCard(
                    icon: Icons.sensors_outlined,
                    label: 'Capteurs',
                    value: '${data.sensors.total}',
                    color: Colors.teal,
                  ),
                  const SizedBox(width: 8),
                  _MetricCard(
                    icon: Icons.pending_actions_outlined,
                    label: 'En attente',
                    value: '$pendingCommands',
                    color: Colors.orange,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.check_circle_outline,
                      color: Colors.green),
                  title: const Text('API connectée'),
                  subtitle: Text(
                    '$activeDevices appareil(s) actif(s) sur ${data.devices.total}',
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Appareils récents',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (data.devices.isEmpty)
                const EmptyView(message: 'Aucun appareil enregistré.')
              else
                ...data.devices.items.take(3).map(
                      (device) => Card(
                        child: ListTile(
                          leading: Icon(
                            Icons.router,
                          ),
                          title: Text(device.name),
                          subtitle: Text(
                            <String?>[
                              device.location,
                              device.lastSeenAt == null
                                  ? null
                                  : 'Vu le ${device.lastSeenAt!.toLocal().toString().substring(0, 16)}',
                            ].whereType<String>().join(' • '),
                          ),
                          trailing: device.isActive
                              ? const Icon(Icons.circle,
                                  size: 12, color: Colors.green)
                              : const Icon(Icons.circle,
                                  size: 12, color: Colors.grey),
                        ),
                      ),
                    ),
            ],
          ),
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Column(
            children: <Widget>[
              Icon(icon, color: color),
              const SizedBox(height: 8),
              Text(value, style: theme.textTheme.headlineSmall),
              const SizedBox(
                height: 4,
              ),
              Text(
                label,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
