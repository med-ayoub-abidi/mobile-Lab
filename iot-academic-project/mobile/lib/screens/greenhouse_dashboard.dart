import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/greenhouse_snapshot.dart';
import '../services/greenhouse_api.dart';
import 'devices_screen.dart';

const _green = Color(0xFF1F4D3A);

class GreenhouseDashboard extends StatefulWidget {
  const GreenhouseDashboard({
    super.key,
    required this.api,
    this.onSnapshotUpdated,
    this.onSnapshotError,
  });

  final GreenhouseApi api;
  final ValueChanged<GreenhouseSnapshot>? onSnapshotUpdated;
  final ValueChanged<Object>? onSnapshotError;

  @override
  State<GreenhouseDashboard> createState() => _GreenhouseDashboardState();
}

class _GreenhouseDashboardState extends State<GreenhouseDashboard> {
  static const _refreshInterval = Duration(seconds: 30);

  GreenhouseSnapshot? _snapshot;
  Object? _loadError;
  bool _isLoading = true;
  bool _isRefreshing = false;
  DateTime? _lastUpdated;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _loadSnapshot();
    _refreshTimer = Timer.periodic(_refreshInterval, (_) => _loadSnapshot());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadSnapshot() async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    if (_snapshot == null && mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }

    try {
      final snapshot = await widget.api.fetchSnapshot();
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _lastUpdated = DateTime.now();
        _loadError = null;
      });
      widget.onSnapshotUpdated?.call(snapshot);
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadError = error);
      widget.onSnapshotError?.call(error);
    } finally {
      _isRefreshing = false;
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _refresh() => _loadSnapshot();

  void _retry() {
    _loadSnapshot();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: _isLoading && _snapshot == null
            ? const Center(child: CircularProgressIndicator(color: _green))
            : _loadError != null && _snapshot == null
            ? _LoadError(error: _loadError!, onRetry: _retry)
            : _snapshot == null
            ? const Center(child: Text('No greenhouse data available.'))
            : _dashboard(_snapshot!),
      ),
    );
  }

  Widget _dashboard(GreenhouseSnapshot snapshot) {
    final readings = snapshot.sensors
        .map(
          (sensor) =>
              (sensor: sensor, measurement: snapshot.latestReadingFor(sensor)),
        )
        .toList();

    return RefreshIndicator(
      color: _green,
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
        children: [
          _DashboardHeader(
            onRefresh: _refresh,
            onOpenDevices: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DevicesScreen(api: widget.api),
              ),
            ),
          ),
          const SizedBox(height: 20),
          _WelcomeCard(
            sensorCount: snapshot.sensors.length,
            lastUpdated: _lastUpdated,
            isConnected: _loadError == null,
          ),
          if (_loadError != null) ...[
            const SizedBox(height: 10),
            _StaleDataNotice(
              message: 'Refresh failed: $_loadError',
              lastUpdated: _lastUpdated,
            ),
          ],
          const SizedBox(height: 27),
          _SectionHeading(
            title: 'Environment',
            detail: '${snapshot.sensors.length} sensors',
          ),
          const SizedBox(height: 13),
          if (readings.isEmpty)
            const _EmptySensors()
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth > 520 ? 3 : 2;
                return GridView.builder(
                  itemCount: readings.length,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 11,
                    mainAxisSpacing: 11,
                    childAspectRatio: columns == 2 ? 1.22 : 1.08,
                  ),
                  itemBuilder: (context, index) {
                    final reading = readings[index];
                    return _SensorCard(
                      sensor: reading.sensor,
                      measurement: reading.measurement,
                    );
                  },
                );
              },
            ),
        ],
      ),
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({
    required this.sensorCount,
    required this.lastUpdated,
    required this.isConnected,
  });

  final int sensorCount;
  final DateTime? lastUpdated;
  final bool isConnected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(21),
      decoration: BoxDecoration(
        color: _green,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: isConnected
                      ? const Color(0xFF9ED7A5)
                      : const Color(0xFFFFB4AB),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isConnected ? 'API CONNECTED' : 'CONNECTION ISSUE',
                  style: const TextStyle(
                    color: Color(0xFFD4E5D6),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              Text(
                lastUpdated == null
                    ? 'Checking…'
                    : 'Updated ${_formatTime(lastUpdated!)}',
                style: const TextStyle(color: Color(0xFFD4E5D6), fontSize: 10),
              ),
            ],
          ),
          const SizedBox(height: 19),
          Text(
            sensorCount == 0 ? 'Your greenhouse' : 'Your garden, at a glance',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              height: 1.15,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            sensorCount == 0
                ? 'No sensors registered yet. Add sensors to start monitoring.'
                : '$sensorCount sensors registered in your greenhouse.',
            style: const TextStyle(
              color: Color(0xFFD4E5D6),
              fontSize: 12,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({
    required this.onRefresh,
    required this.onOpenDevices,
  });

  final Future<void> Function() onRefresh;
  final VoidCallback onOpenDevices;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(Icons.eco_rounded, color: colors.onPrimaryContainer),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'GREENHOUSE',
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'My greenhouse',
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _formatDate(DateTime.now()),
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Devices and sensors',
          onPressed: onOpenDevices,
          icon: const Icon(Icons.devices_other_rounded),
          color: colors.primary,
        ),
        IconButton(
          tooltip: 'Refresh readings',
          onPressed: () => onRefresh(),
          icon: const Icon(Icons.refresh_rounded),
          color: colors.primary,
        ),
      ],
    );
  }
}

class _StaleDataNotice extends StatelessWidget {
  const _StaleDataNotice({required this.message, required this.lastUpdated});

  final String message;
  final DateTime? lastUpdated;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.cloud_off_rounded,
            size: 18,
            color: colors.onErrorContainer,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              lastUpdated == null
                  ? message
                  : '$message · Showing data from ${_formatTime(lastUpdated!)}',
              style: TextStyle(color: colors.onErrorContainer, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ).copyWith(color: colors.onSurface),
          ),
        ),
        Text(
          detail,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ).copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _SensorCard extends StatelessWidget {
  const _SensorCard({required this.sensor, required this.measurement});

  final GreenhouseSensor sensor;
  final SensorMeasurement? measurement;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (icon, tint, background) = switch (sensor.type.toLowerCase()) {
      'temperature' => (
        Icons.thermostat_rounded,
        const Color(0xFFC56C45),
        const Color(0xFFFFF0E8),
      ),
      'air_humidity' => (
        Icons.water_drop_outlined,
        const Color(0xFF5186A1),
        const Color(0xFFEAF4F8),
      ),
      'soil_moisture' => (
        Icons.grass_rounded,
        const Color(0xFF6D8B50),
        const Color(0xFFEEF3E7),
      ),
      'light' => (
        Icons.wb_sunny_outlined,
        const Color(0xFFB18A36),
        const Color(0xFFFBF4E3),
      ),
      _ => (Icons.sensors_rounded, _green, const Color(0xFFEAF0E9)),
    };
    final label = sensor.label?.trim().isNotEmpty == true
        ? sensor.label!
        : _prettyName(sensor.type);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 18, color: tint),
              ),
              const Spacer(),
              Icon(
                measurement == null ? Icons.more_horiz_rounded : Icons.circle,
                size: measurement == null ? 17 : 7,
                color: measurement == null
                    ? colors.onSurfaceVariant
                    : const Color(0xFF64A878),
              ),
            ],
          ),
          const Spacer(),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ).copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 3),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  measurement == null ? '--' : _formatValue(measurement!.value),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.7,
                  ).copyWith(color: colors.onSurface),
                ),
              ),
              if (sensor.unit.isNotEmpty) ...[
                const SizedBox(width: 4),
                Text(
                  sensor.unit,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ).copyWith(color: colors.onSurfaceVariant),
                ),
              ],
            ],
          ),
          if (measurement != null)
            Text(
              'Updated ${_formatTime(measurement!.measuredAt)}',
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 9),
            ),
        ],
      ),
    );
  }
}

class _EmptySensors extends StatelessWidget {
  const _EmptySensors();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(Icons.sensors_off_rounded, color: colors.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'No sensors found. Add sensors through the backend to see readings here.',
              style: TextStyle(
                color: colors.onSurfaceVariant,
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

class _LoadError extends StatelessWidget {
  const _LoadError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: Color(0xFF9C3F36),
              size: 38,
            ),
            const SizedBox(height: 14),
            Text(
              'Could not reach your greenhouse',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ).copyWith(color: colors.onSurface),
            ),
            const SizedBox(height: 8),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 12,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
              style: FilledButton.styleFrom(backgroundColor: _green),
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

String _prettyName(String value) => value
    .split(RegExp(r'[_\s]+'))
    .where((part) => part.isNotEmpty)
    .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
    .join(' ');

String _formatTime(DateTime value) {
  final local = value.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

String _formatDate(DateTime value) {
  const weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  final date = value.toLocal();
  return '${weekdays[date.weekday - 1]}, ${date.day} ${months[date.month - 1]}';
}
