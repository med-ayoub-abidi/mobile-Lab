import 'package:material_ui/material_ui.dart';

import '../models/actuator_command.dart';
import '../models/greenhouse_device.dart';
import '../models/greenhouse_snapshot.dart';
import '../services/greenhouse_api.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key, required this.api});

  final GreenhouseApi api;

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  GreenhouseSnapshot? _snapshot;
  List<ActuatorCommand> _commands = [];
  List<GreenhouseDevice> _devices = [];
  Object? _error;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      late GreenhouseSnapshot snapshot;
      late List<ActuatorCommand> commands;
      late List<GreenhouseDevice> devices;
      await Future.wait<void>([
        widget.api.fetchSnapshot().then((value) => snapshot = value),
        widget.api.fetchCommands().then((value) => commands = value),
        widget.api.fetchDevices().then((value) => devices = value),
      ]);
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _commands = commands;
        _devices = devices;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<_GreenhouseAlert> _evaluateAlerts() {
    final alerts = <_GreenhouseAlert>[];
    final snapshot = _snapshot;
    if (snapshot != null) {
      for (final sensor in snapshot.sensors) {
        final reading = snapshot.latestReadingFor(sensor);
        if (reading == null) continue;

        final type = sensor.type.toLowerCase();
        final unit = sensor.unit.trim().toLowerCase();
        if (type == 'temperature' &&
            const {'c', '°c', 'celsius'}.contains(unit) &&
            reading.value > 35) {
          alerts.add(
            _GreenhouseAlert(
              title: 'High temperature',
              detail:
                  '${sensor.label ?? 'Sensor #${sensor.id}'} is ${reading.value.toStringAsFixed(1)} ${sensor.unit} (rule: above 35 °C).',
              occurredAt: reading.measuredAt,
              severity: _AlertSeverity.critical,
              icon: Icons.thermostat_rounded,
            ),
          );
        }
        if (type == 'soil_moisture' &&
            const {'%', 'percent', 'percentage'}.contains(unit) &&
            reading.value < 20) {
          alerts.add(
            _GreenhouseAlert(
              title: 'Low soil moisture',
              detail:
                  '${sensor.label ?? 'Sensor #${sensor.id}'} is ${reading.value.toStringAsFixed(1)}${sensor.unit} (rule: below 20%).',
              occurredAt: reading.measuredAt,
              severity: _AlertSeverity.warning,
              icon: Icons.grass_rounded,
            ),
          );
        }
      }
    }

    for (final device in _devices.where((device) => device.isActive == false)) {
      alerts.add(
        _GreenhouseAlert(
          title: 'Device disabled',
          detail: '${device.name} is marked inactive by the backend.',
          occurredAt: device.lastSeenAt,
          severity: _AlertSeverity.warning,
          icon: Icons.router_rounded,
        ),
      );
    }

    for (final command in _commands.where(
      (command) => command.status.toLowerCase() == 'failed',
    )) {
      alerts.add(
        _GreenhouseAlert(
          title: 'Actuator command failed',
          detail:
              '${command.actuator} ${command.action} request failed (command #${command.id}).',
          occurredAt: command.executedAt ?? command.createdAt,
          severity: _AlertSeverity.critical,
          icon: Icons.error_outline_rounded,
        ),
      );
    }

    alerts.sort(
      (first, second) =>
          (second.occurredAt ?? DateTime.fromMillisecondsSinceEpoch(0))
              .compareTo(
                first.occurredAt ?? DateTime.fromMillisecondsSinceEpoch(0),
              ),
    );
    return alerts;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final alerts = _evaluateAlerts();
    if (_isLoading && _snapshot == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _snapshot == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_rounded, color: colors.error, size: 32),
              const SizedBox(height: 10),
              Text(
                'Could not load alert data: $_error',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed: () => _load(),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: colors.primary,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        children: [
          Text(
            'Alerts',
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 26,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Conditions evaluated from the latest backend readings.',
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              'Some sources could not be refreshed: $_error',
              style: TextStyle(color: colors.error, fontSize: 12),
            ),
          ],
          const SizedBox(height: 18),
          if (alerts.isEmpty)
            _NoAlerts(isLoading: _isLoading)
          else
            for (final alert in alerts) ...[
              _AlertCard(alert: alert),
              const SizedBox(height: 10),
            ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'Client-side rules: temperature above 35 °C and soil moisture below 20% (only for recognized Celsius and percentage units). Disabled devices and failed commands use backend status. This is not a backend alert history or push notification service.',
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 11,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _AlertSeverity { warning, critical }

class _GreenhouseAlert {
  const _GreenhouseAlert({
    required this.title,
    required this.detail,
    required this.occurredAt,
    required this.severity,
    required this.icon,
  });

  final String title;
  final String detail;
  final DateTime? occurredAt;
  final _AlertSeverity severity;
  final IconData icon;
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.alert});

  final _GreenhouseAlert alert;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isCritical = alert.severity == _AlertSeverity.critical;
    final tint = isCritical ? colors.error : colors.tertiary;
    final time = alert.occurredAt == null
        ? 'Time unavailable'
        : _formatDate(alert.occurredAt!);

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(alert.icon, color: tint, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        alert.title,
                        style: TextStyle(
                          color: colors.onSurface,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      isCritical ? 'HIGH' : 'NOTICE',
                      style: TextStyle(
                        color: tint,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  alert.detail,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  time,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoAlerts extends StatelessWidget {
  const _NoAlerts({required this.isLoading});

  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(
            isLoading
                ? Icons.hourglass_top_rounded
                : Icons.check_circle_outline,
            color: colors.primary,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              isLoading
                  ? 'Checking available readings…'
                  : 'No conditions currently match the client-side rules.',
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatDate(DateTime date) {
  final local = date.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.day}/${local.month}/${local.year} $hour:$minute';
}
