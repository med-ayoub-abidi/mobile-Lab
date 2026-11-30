import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../data/models.dart';
import '../widgets/status_views.dart';

class SensorsScreen extends StatefulWidget {
  const SensorsScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<SensorsScreen> createState() => _SensorsScreenState();
}

class _SensorsScreenState extends State<SensorsScreen> {
  late Future<ApiCollection<SensorInfo>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.api.fetchSensors();
  }

  void _refresh() {
    final future = widget.api.fetchSensors();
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

  IconData _iconFor(String type) {
    final value = type.toLowerCase();
    if (value.contains('temp')) {
      return Icons.thermostat_outlined;
    }
    if (value.contains('hum')) {
      return Icons.water_drop_outlined;
    }
    if (value.contains('light') || value.contains('lum')) {
      return Icons.lightbulb_outline;
    }
    return Icons.sensors_outlined;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ApiCollection<SensorInfo>>(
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
                EmptyView(message: 'Aucun capteur déclaré.'),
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
              final sensor = data.items[index];
              return Card(
                child: ListTile(
                  leading: Icon(_iconFor(sensor.type), color: Colors.teal),
                  title: Text(sensor.label ?? sensor.type),
                  subtitle: Text('Type : ${sensor.type}'),
                  trailing: Chip(label: Text(sensor.unit)),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
