import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../data/models.dart';
import '../widgets/status_views.dart';

class DevicesScreen extends StatefulWidget {
  const DevicesScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  late Future<ApiCollection<DeviceInfo>> _future;

  @override
  void initState() {
    super.initState();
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
