import 'package:material_ui/material_ui.dart';

import '../core/analytics/measurement_analytics.dart';
import '../models/greenhouse_snapshot.dart';

const _forest = Color(0xFF1F4D3A);

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({
    super.key,
    required this.snapshot,
    required this.onRefresh,
    this.now,
    this.error,
    this.isLoading = false,
  });

  final GreenhouseSnapshot? snapshot;
  final Future<void> Function() onRefresh;
  final DateTime? now;
  final Object? error;
  final bool isLoading;

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  MeasurementRange _range = MeasurementRange.day;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final snapshot = widget.snapshot;
    if (snapshot == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.isLoading)
                const CircularProgressIndicator()
              else
                Icon(
                  widget.error == null
                      ? Icons.hourglass_empty_rounded
                      : Icons.cloud_off_rounded,
                  color: colors.onSurfaceVariant,
                  size: 34,
                ),
              const SizedBox(height: 14),
              Text(
                widget.isLoading
                    ? 'Loading sensor history…'
                    : widget.error == null
                    ? 'Sensor history is not available yet.'
                    : 'Could not load sensor history: ${widget.error}',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
              ),
              if (!widget.isLoading) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: widget.onRefresh,
                  child: const Text('Try again'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      color: colors.primary,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Text(
            'Statistics',
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Explore sensor history from your greenhouse.',
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
          ),
          const SizedBox(height: 21),
          SegmentedButton<MeasurementRange>(
            segments: [
              for (final range in MeasurementRange.values)
                ButtonSegment(value: range, label: Text(range.label)),
            ],
            selected: {_range},
            showSelectedIcon: false,
            onSelectionChanged: (selection) =>
                setState(() => _range = selection.first),
          ),
          const SizedBox(height: 18),
          if (snapshot.sensors.isEmpty)
            const _StatisticsEmpty(
              message: 'No sensors are registered yet. Once the backend has sensors and measurements, their history will appear here.',
            )
          else
            for (final sensor in snapshot.sensors) ...[
              _SensorHistoryCard(
                sensor: sensor,
                analytics: MeasurementAnalytics.calculate(
                  measurements: snapshot.measurements,
                  sensorId: sensor.id,
                  range: _range,
                  now: widget.now,
                ),
                range: _range,
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class _SensorHistoryCard extends StatelessWidget {
  const _SensorHistoryCard({
    required this.sensor,
    required this.analytics,
    required this.range,
  });

  final GreenhouseSensor sensor;
  final MeasurementAnalytics analytics;
  final MeasurementRange range;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final title = sensor.label?.trim().isNotEmpty == true
        ? sensor.label!
        : sensor.type.replaceAll('_', ' ');
    return Container(
      padding: const EdgeInsets.all(16),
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
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${analytics.readings.length} readings',
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (analytics.readings.isEmpty)
            _NoMeasurements(range: range)
          else ...[
            _StatisticsSummary(analytics: analytics, unit: sensor.unit),
            const SizedBox(height: 12),
            _InteractiveMeasurementChart(
              readings: analytics.readings,
              unit: sensor.unit,
              color: _chartColor(sensor.type),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatisticsSummary extends StatelessWidget {
  const _StatisticsSummary({required this.analytics, required this.unit});

  final MeasurementAnalytics analytics;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _SummaryValue(label: 'MIN', value: analytics.minimum!, unit: unit),
        _SummaryValue(label: 'AVERAGE', value: analytics.average!, unit: unit),
        _SummaryValue(label: 'MAX', value: analytics.maximum!, unit: unit),
      ],
    );
  }
}

class _SummaryValue extends StatelessWidget {
  const _SummaryValue({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final double value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${_formatValue(value)}${unit.isEmpty ? '' : ' $unit'}',
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _NoMeasurements extends StatelessWidget {
  const _NoMeasurements({required this.range});

  final MeasurementRange range;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Icon(Icons.show_chart_rounded, color: colors.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'No measurements in the last ${range.label}.',
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatisticsEmpty extends StatelessWidget {
  const _StatisticsEmpty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.insights_rounded, color: colors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InteractiveMeasurementChart extends StatefulWidget {
  const _InteractiveMeasurementChart({
    required this.readings,
    required this.unit,
    required this.color,
  });

  final List<SensorMeasurement> readings;
  final String unit;
  final Color color;

  @override
  State<_InteractiveMeasurementChart> createState() =>
      _InteractiveMeasurementChartState();
}

class _InteractiveMeasurementChartState
    extends State<_InteractiveMeasurementChart> {
  int? _selectedIndex;

  void _selectPoint(Offset position, double width) {
    final count = widget.readings.length;
    if (count < 2 || width <= 0) return;
    final index = (position.dx / width * (count - 1)).round().clamp(
      0,
      count - 1,
    );
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final selectedIndex = _selectedIndex ?? widget.readings.length - 1;
    final selected = widget.readings[selectedIndex];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_formatChartDate(selected.measuredAt)} · '
          '${_formatValue(selected.value)}${widget.unit.isEmpty ? '' : ' ${widget.unit}'}',
          style: TextStyle(
            color: colors.onSurfaceVariant,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          key: const Key('measurement-chart'),
          height: 132,
          width: double.infinity,
          child: LayoutBuilder(
            builder: (context, constraints) => Semantics(
              label: '${widget.readings.length} historical sensor readings',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) =>
                    _selectPoint(details.localPosition, constraints.maxWidth),
                onHorizontalDragUpdate: (details) =>
                    _selectPoint(details.localPosition, constraints.maxWidth),
                child: CustomPaint(
                  painter: _MeasurementChartPainter(
                    readings: widget.readings,
                    lineColor: widget.color,
                    gridColor: colors.outlineVariant,
                    selectedIndex: _selectedIndex,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MeasurementChartPainter extends CustomPainter {
  const _MeasurementChartPainter({
    required this.readings,
    required this.lineColor,
    required this.gridColor,
    required this.selectedIndex,
  });

  final List<SensorMeasurement> readings;
  final Color lineColor;
  final Color gridColor;
  final int? selectedIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (readings.isEmpty || size.isEmpty) return;
    const horizontalInset = 7.0;
    const verticalInset = 10.0;
    final chart = Rect.fromLTRB(
      horizontalInset,
      verticalInset,
      size.width - horizontalInset,
      size.height - verticalInset,
    );
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.7;
    for (var row = 0; row < 4; row++) {
      final y = chart.top + chart.height * row / 3;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
    }

    final minValue = readings
        .map((reading) => reading.value)
        .reduce((a, b) => a < b ? a : b);
    final maxValue = readings
        .map((reading) => reading.value)
        .reduce((a, b) => a > b ? a : b);
    final span = maxValue - minValue;
    final points = <Offset>[
      for (var i = 0; i < readings.length; i++)
        Offset(
          readings.length == 1
              ? chart.center.dx
              : chart.left + chart.width * i / (readings.length - 1),
          chart.bottom -
              (span == 0 ? 0.5 : (readings[i].value - minValue) / span) *
                  chart.height,
        ),
    ];

    if (points.length > 1) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = lineColor
          ..strokeWidth = 2.5
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    final selectedPoint = points[selectedIndex ?? points.length - 1];
    canvas.drawCircle(selectedPoint, 5, Paint()..color = lineColor);
    canvas.drawCircle(selectedPoint, 2, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _MeasurementChartPainter oldDelegate) =>
      oldDelegate.readings != readings ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.selectedIndex != selectedIndex;
}

Color _chartColor(String type) => switch (type.toLowerCase()) {
  'temperature' => const Color(0xFFC56C45),
  'air_humidity' => const Color(0xFF5186A1),
  'soil_moisture' => const Color(0xFF6D8B50),
  'light' => const Color(0xFFB18A36),
  _ => _forest,
};

String _formatValue(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(1);

String _formatChartDate(DateTime value) {
  final local = value.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$month/$day $hour:$minute';
}
