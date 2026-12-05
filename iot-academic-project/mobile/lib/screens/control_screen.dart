import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/actuator_command.dart';
import '../models/greenhouse_device.dart';
import '../services/greenhouse_api.dart';

const _forest = Color(0xFF1F4D3A);

class ControlScreen extends StatefulWidget {
  const ControlScreen({super.key, required this.api});

  final GreenhouseApi api;

  @override
  State<ControlScreen> createState() => _ControlScreenState();
}

class _ControlScreenState extends State<ControlScreen> {
  static const _durations = [15, 30, 60, 120, 300];

  List<ActuatorCommand> _commands = [];
  List<GreenhouseDevice> _devices = [];
  final Set<String> _pendingActuators = {};
  int _pumpDuration = 60;
  Object? _loadError;
  bool _isLoading = true;
  bool _isRefreshing = false;
  Timer? _statusTimer;

  @override
  void initState() {
    super.initState();
    _loadData();
    _statusTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _refreshCommandStatus(),
    );
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadCommands({bool showLoading = true}) async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    try {
      final commands = await widget.api.fetchCommands();
      if (!mounted) return;
      setState(() {
        _commands = commands;
        _loadError = null;
        if (showLoading) _isLoading = false;
      });
    } catch (error) {
      if (mounted) setState(() => _loadError = error);
    } finally {
      _isRefreshing = false;
      if (mounted && showLoading) setState(() => _isLoading = false);
    }
  }

  Future<void> _refreshCommandStatus() => _loadCommands(showLoading: false);

  Future<void> _loadData() async {
    try {
      final results = await Future.wait([
        widget.api.fetchCommands(),
        widget.api.fetchDevices(),
      ]);
      if (!mounted) return;
      setState(() {
        _commands = results[0] as List<ActuatorCommand>;
        _devices = results[1] as List<GreenhouseDevice>;
        _loadError = null;
        _isLoading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loadError = error;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _submitCommand(
    int deviceId,
    String actuator,
    String action,
  ) async {
    final pendingKey = '$deviceId:$actuator';
    if (_pendingActuators.contains(pendingKey)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.send_rounded),
        title: Text('Send ${_prettyName(actuator)} command?'),
        content: Text(
          'This sends an $action request to the backend. It does not confirm '
          'the physical device state.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send command'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _pendingActuators.add(pendingKey));
    try {
      await widget.api.sendCommand(
        deviceId: deviceId,
        actuator: actuator,
        action: action,
        durationSeconds: actuator == 'pump' && action == 'on'
            ? _pumpDuration
            : null,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${_prettyName(actuator)} $action command submitted'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _loadCommands();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not submit command: $error'),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _pendingActuators.remove(pendingKey));
    }
  }

  ActuatorCommand? _latestCommand(int deviceId, String actuator) {
    ActuatorCommand? latest;
    for (final command in _commands) {
      if (command.actuator != actuator) continue;
      if (command.deviceId != deviceId) continue;
      if (latest == null || command.createdAt.isAfter(latest.createdAt)) {
        latest = command;
      }
    }
    return latest;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final availableDevices = _devices
        .where((device) => device.isActive != false)
        .toList();
    return RefreshIndicator(
      color: colors.primary,
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Text(
            'Device control',
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Send a request to an actuator. Device state is not reported by this API.',
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          _CommandNotice(),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.sync_rounded, size: 14, color: colors.primary),
              const SizedBox(width: 6),
              Text(
                'Live status refresh every 3 seconds',
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
              ),
            ],
          ),
          if (_loadError != null) ...[
            const SizedBox(height: 12),
            _InlineError(
              message: 'Could not load command history: $_loadError',
              onRetry: _loadCommands,
            ),
          ],
          const SizedBox(height: 16),
          if (availableDevices.isEmpty)
            const _NoDevices()
          else
            for (final device in availableDevices) ...[
              _DeviceControlGroup(
                device: device,
                pumpDuration: _pumpDuration,
                durations: _durations,
                latestCommand: _latestCommand,
                isPending: (actuator) =>
                    _pendingActuators.contains('${device.id}:$actuator'),
                onDurationChanged: (value) {
                  if (value != null) setState(() => _pumpDuration = value);
                },
                onCommand: (actuator, action) =>
                    _submitCommand(device.id, actuator, action),
              ),
              const SizedBox(height: 12),
            ],
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Recent commands',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (_isLoading)
                const SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_commands.isEmpty && !_isLoading && _loadError == null)
            const _NoCommands()
          else
            for (final command in _sortedRecentCommands()) ...[
              _CommandHistoryItem(command: command),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }

  List<ActuatorCommand> _sortedRecentCommands() {
    final commands = [..._commands]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return commands.take(8).toList();
  }
}

class _DeviceControlGroup extends StatelessWidget {
  const _DeviceControlGroup({
    required this.device,
    required this.pumpDuration,
    required this.durations,
    required this.latestCommand,
    required this.isPending,
    required this.onDurationChanged,
    required this.onCommand,
  });

  final GreenhouseDevice device;
  final int pumpDuration;
  final List<int> durations;
  final ActuatorCommand? Function(int deviceId, String actuator) latestCommand;
  final bool Function(String actuator) isPending;
  final ValueChanged<int?> onDurationChanged;
  final void Function(String actuator, String action) onCommand;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final enabled = device.isActive != false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.router_rounded, color: colors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                device.name,
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              enabled ? 'Available' : 'Disabled',
              style: TextStyle(
                color: enabled ? colors.primary : colors.error,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        if (device.location != null) ...[
          const SizedBox(height: 3),
          Text(
            device.location!,
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
          ),
        ],
        const SizedBox(height: 9),
        _ActuatorControlCard(
          actuator: 'pump',
          title: 'Irrigation pump',
          subtitle: 'Water your plants',
          icon: Icons.water_drop_rounded,
          latestCommand: latestCommand(device.id, 'pump'),
          isPending: !enabled || isPending('pump'),
          durationSeconds: pumpDuration,
          durations: durations,
          onDurationChanged: enabled ? onDurationChanged : null,
          onCommand: (action) => onCommand('pump', action),
        ),
        const SizedBox(height: 9),
        _ActuatorControlCard(
          actuator: 'fan',
          title: 'Ventilation fan',
          subtitle: 'Air circulation',
          icon: Icons.air_rounded,
          latestCommand: latestCommand(device.id, 'fan'),
          isPending: !enabled || isPending('fan'),
          onCommand: (action) => onCommand('fan', action),
        ),
        const SizedBox(height: 9),
        _ActuatorControlCard(
          actuator: 'led',
          title: 'Grow light',
          subtitle: 'Supplemental lighting',
          icon: Icons.wb_sunny_outlined,
          latestCommand: latestCommand(device.id, 'led'),
          isPending: !enabled || isPending('led'),
          onCommand: (action) => onCommand('led', action),
        ),
      ],
    );
  }
}

class _NoDevices extends StatelessWidget {
  const _NoDevices();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        'No devices are available for this account. Register a device in the backend to enable controls.',
        style: TextStyle(
          color: colors.onSurfaceVariant,
          fontSize: 12,
          height: 1.4,
        ),
      ),
    );
  }
}

class _ActuatorControlCard extends StatelessWidget {
  const _ActuatorControlCard({
    required this.actuator,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.latestCommand,
    required this.isPending,
    required this.onCommand,
    this.durationSeconds,
    this.durations,
    this.onDurationChanged,
  });

  final String actuator;
  final String title;
  final String subtitle;
  final IconData icon;
  final ActuatorCommand? latestCommand;
  final bool isPending;
  final ValueChanged<String> onCommand;
  final int? durationSeconds;
  final List<int>? durations;
  final ValueChanged<int?>? onDurationChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: colors.onPrimaryContainer),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              if (latestCommand != null)
                _CommandStatus(status: latestCommand!.status),
            ],
          ),
          if (durationSeconds != null && durations != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Irrigation duration',
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ),
                DropdownButton<int>(
                  value: durationSeconds,
                  items: [
                    for (final seconds in durations!)
                      DropdownMenuItem(
                        value: seconds,
                        child: Text('$seconds sec'),
                      ),
                  ],
                  onChanged: isPending ? null : onDurationChanged,
                ),
              ],
            ),
          ],
          const SizedBox(height: 13),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: Key('$actuator-control-off'),
                  onPressed: isPending ? null : () => onCommand('off'),
                  child: const Text('Turn off'),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: FilledButton(
                  key: Key('$actuator-control-on'),
                  onPressed: isPending ? null : () => onCommand('on'),
                  style: FilledButton.styleFrom(backgroundColor: _forest),
                  child: isPending
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Turn on'),
                ),
              ),
            ],
          ),
          if (latestCommand != null) ...[
            const SizedBox(height: 9),
            Text(
              'Last request: ${latestCommand!.action.toUpperCase()} · '
              '${_formatDate(latestCommand!.createdAt)}',
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 10),
            ),
          ],
        ],
      ),
    );
  }
}

class _CommandStatus extends StatelessWidget {
  const _CommandStatus({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (label, icon, color) = switch (status.toLowerCase()) {
      'executed' => (
        'Executed',
        Icons.check_circle_outline_rounded,
        const Color(0xFF32744A),
      ),
      'failed' => ('Failed', Icons.error_outline_rounded, colors.error),
      'expired' => (
        'Expired',
        Icons.hourglass_disabled_rounded,
        colors.onSurfaceVariant,
      ),
      _ => ('Pending', Icons.schedule_rounded, const Color(0xFF9A6B18)),
    };
    return Semantics(
      label: 'Command status: $label',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CommandHistoryItem extends StatelessWidget {
  const _CommandHistoryItem({required this.command});

  final ActuatorCommand command;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          Icon(Icons.tune_rounded, color: colors.primary, size: 18),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              '${_prettyName(command.actuator)} · ${command.action.toUpperCase()}',
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          _CommandStatus(status: command.status),
        ],
      ),
    );
  }
}

class _CommandNotice extends StatelessWidget {
  const _CommandNotice();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, color: colors.onSecondaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'A submitted command is a request only. Physical state is not available from the current API.',
              style: TextStyle(
                color: colors.onSecondaryContainer,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: colors.onErrorContainer, fontSize: 11),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _NoCommands extends StatelessWidget {
  const _NoCommands();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Text(
      'No actuator commands have been recorded.',
      style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
    );
  }
}

String _prettyName(String value) => value
    .replaceAll('_', ' ')
    .split(' ')
    .map(
      (word) =>
          word.isEmpty ? word : '${word[0].toUpperCase()}${word.substring(1)}',
    )
    .join(' ');

String _formatDate(DateTime value) {
  final local = value.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}
