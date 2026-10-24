import 'package:flutter/material.dart';

import '../services/health_api_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_icons.dart';
import 'app_icon.dart';
import 'health_line_chart.dart';

const _metricLabels = {
  HealthMetric.heartRate: 'Nhịp tim',
  HealthMetric.spo2: 'SpO₂',
  HealthMetric.temperature: 'Nhiệt độ',
};

const _metricUnits = {
  HealthMetric.heartRate: 'BPM',
  HealthMetric.spo2: '%',
  HealthMetric.temperature: '°C',
};

String _two(int value) => value.toString().padLeft(2, '0');

String _fmtValue(HealthMetric metric, double? value) {
  if (value == null) return '–';
  return metric == HealthMetric.temperature
      ? value.toStringAsFixed(1)
      : value.round().toString();
}

Color _lineColor(HealthMetric metric, bool isDark) {
  switch (metric) {
    case HealthMetric.heartRate:
      return isDark ? AppColors.primary : AppColors.primaryDeep;
    case HealthMetric.spo2:
      return isDark ? AppColors.secondary : AppColors.secondaryDeep;
    case HealthMetric.temperature:
      return isDark ? AppColors.butter : AppColors.warningDeep;
  }
}

String _labelFor(HealthRow row, HealthGranularity granularity) {
  switch (granularity) {
    case HealthGranularity.hour:
      return '${_two(row.start.hour)}:00';
    case HealthGranularity.day:
    case HealthGranularity.week:
      return '${_two(row.start.day)}/${_two(row.start.month)}';
  }
}

/// Thẻ biểu đồ chính: tiêu đề chỉ số, bộ chọn chỉ số (khi bộ lọc là "Tất cả"),
/// biểu đồ đường và chú giải.
class HealthChartCard extends StatefulWidget {
  final HealthReport report;

  /// Chỉ số đang lọc ở màn hình; null = "Tất cả" (cho phép đổi chỉ số ngay trên thẻ).
  final HealthMetric? filterMetric;

  /// Báo cho màn hình biết chỉ số đang xem để khối nhận định khớp với biểu đồ.
  final ValueChanged<HealthMetric>? onMetricChanged;

  const HealthChartCard({
    super.key,
    required this.report,
    required this.filterMetric,
    this.onMetricChanged,
  });

  @override
  State<HealthChartCard> createState() => _HealthChartCardState();
}

class _HealthChartCardState extends State<HealthChartCard> {
  late HealthMetric _active = widget.filterMetric ?? HealthMetric.heartRate;

  @override
  void didUpdateWidget(covariant HealthChartCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.filterMetric != null && widget.filterMetric != oldWidget.filterMetric) {
      _active = widget.filterMetric!;
    } else if (widget.filterMetric == null && oldWidget.filterMetric != null) {
      _active = HealthMetric.heartRate;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = isDark ? Colors.white : AppColors.ink900;
    final muted = isDark ? AppColors.ink400 : AppColors.ink500;
    final border = isDark ? AppColors.ink700 : AppColors.ink200;

    final metric = _active;
    final unit = _metricUnits[metric]!;
    final threshold = widget.report.thresholds[metric];
    final average = widget.report.current.averages[metric];
    final lineColor = _lineColor(metric, isDark);

    final rows = widget.report.rows.reversed.toList(growable: false);
    final points = [
      for (final row in rows)
        HealthChartPoint(
          label: _labelFor(row, widget.report.granularity),
          avg: row.stats[metric]?.avg,
          min: row.stats[metric]?.min,
          max: row.stats[metric]?.max,
          abnormal: row.abnormal.of(metric),
          time: row.start,
        ),
    ];
    final hasData = points.any((point) => point.avg != null);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.ink800 : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _metricLabels[metric]!,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: text),
              ),
              const SizedBox(width: 5),
              Text(
                unit,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: muted),
              ),
              const Spacer(),
              Text(
                'TB ',
                style: TextStyle(fontSize: 12, color: muted),
              ),
              Text(
                _fmtValue(metric, average),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: lineColor),
              ),
              const SizedBox(width: 3),
              Text(
                unit,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: muted),
              ),
            ],
          ),
          if (widget.filterMetric == null) ...[
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final item in HealthMetric.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: _MetricPill(
                        label: _metricLabels[item]!,
                        active: item == metric,
                        isDark: isDark,
                        onTap: () {
                          setState(() => _active = item);
                          widget.onMetricChanged?.call(item);
                        },
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
          if (!hasData)
            SizedBox(
              height: 226,
              child: Center(
                child: Text(
                  'Không có dữ liệu cho chỉ số này trong kỳ',
                  style: TextStyle(fontSize: 13, color: muted),
                ),
              ),
            )
          else
            HealthLineChart(
              points: points,
              threshold: threshold,
              unit: unit,
              lineColor: lineColor,
            ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              _LegendItem(
                label: 'Trung bình',
                color: muted,
                child: Container(
                  width: 14,
                  height: 2.5,
                  decoration: BoxDecoration(
                    color: lineColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              _LegendItem(
                label: 'Min – max',
                color: muted,
                child: Container(
                  width: 5,
                  height: 12,
                  decoration: BoxDecoration(
                    color: lineColor.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              if (threshold?.normalLow != null && threshold?.normalHigh != null)
                _LegendItem(
                  label: 'Vùng bình thường',
                  color: muted,
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.successDeep.withValues(alpha: 0.25) : AppColors.successSoft,
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(
                        color: isDark ? AppColors.successDeep : AppColors.sage,
                        width: 0.8,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  final String label;
  final bool active;
  final bool isDark;
  final VoidCallback onTap;

  const _MetricPill({
    required this.label,
    required this.active,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = isDark ? AppColors.primary : AppColors.primaryDeep;
    final muted = isDark ? AppColors.ink400 : AppColors.ink500;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: active
                ? (isDark ? AppColors.primaryDeep.withValues(alpha: 0.25) : AppColors.primarySoft)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? activeColor : (isDark ? AppColors.ink600 : AppColors.ink200),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? activeColor : muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final String label;
  final Color color;
  final Widget child;

  const _LegendItem({
    required this.label,
    required this.color,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        child,
        const SizedBox(width: 5),
        Text(label, style: TextStyle(fontSize: 10.5, color: color)),
      ],
    );
  }
}

/// Ba thẻ tổng hợp: nhịp tim trung bình, nhiệt độ trung bình, số lần bất thường.
class HealthSummaryCards extends StatelessWidget {
  final HealthReport report;
  final HealthMetric? filterMetric;

  const HealthSummaryCards({
    super.key,
    required this.report,
    required this.filterMetric,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rows = report.rows.reversed.toList(growable: false);

    List<double> valuesOf(HealthMetric metric) => [
          for (final row in rows)
            if (row.stats[metric]?.avg != null) row.stats[metric]!.avg,
        ];

    return Row(
      children: [
        Expanded(
          child: _SummaryCard(
            label: 'Nhịp tim TB',
            value: _fmtValue(HealthMetric.heartRate, report.current.averages[HealthMetric.heartRate]),
            unit: 'BPM',
            color: _lineColor(HealthMetric.heartRate, isDark),
            sparkline: valuesOf(HealthMetric.heartRate),
            isDark: isDark,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryCard(
            label: 'Nhiệt độ TB',
            value: _fmtValue(HealthMetric.temperature, report.current.averages[HealthMetric.temperature]),
            unit: '°C',
            color: _lineColor(HealthMetric.temperature, isDark),
            sparkline: valuesOf(HealthMetric.temperature),
            isDark: isDark,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryCard(
            label: 'Bất thường',
            value: '${report.current.abnormal.of(filterMetric)}',
            unit: 'lần',
            color: AppColors.dangerText(isDark),
            sparkline: [
              for (final row in rows) row.abnormal.of(filterMetric).toDouble(),
            ],
            isDark: isDark,
            danger: true,
          ),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final Color color;
  final List<double> sparkline;
  final bool isDark;
  final bool danger;

  const _SummaryCard({
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
    required this.sparkline,
    required this.isDark,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final muted = isDark ? AppColors.ink400 : AppColors.ink500;
    final text = danger
        ? AppColors.dangerText(isDark)
        : (isDark ? Colors.white : AppColors.ink900);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 8),
      decoration: BoxDecoration(
        color: isDark ? AppColors.ink800 : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isDark ? AppColors.ink700 : AppColors.ink200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: muted),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    color: text,
                  ),
                ),
                const SizedBox(width: 3),
                Text(
                  unit,
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          HealthSparkline(values: sparkline, color: color),
        ],
      ),
    );
  }
}

/// Danh sách các lần vượt ngưỡng gần nhất; bấm "Xem tất cả" để lọc sang chế độ bất thường.
class HealthAbnormalSection extends StatelessWidget {
  final List<HealthAbnormalReading> readings;
  final bool isDark;
  final VoidCallback? onViewAll;
  final int maxItems;

  const HealthAbnormalSection({
    super.key,
    required this.readings,
    required this.isDark,
    this.onViewAll,
    this.maxItems = 3,
  });

  @override
  Widget build(BuildContext context) {
    if (readings.isEmpty) return const SizedBox.shrink();
    final text = isDark ? Colors.white : AppColors.ink900;
    final muted = isDark ? AppColors.ink400 : AppColors.ink500;
    final danger = AppColors.dangerText(isDark);
    final line = isDark ? AppColors.ink700 : AppColors.ink100;
    final shown = readings.take(maxItems).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Các lần vượt ngưỡng',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: text),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.dangerSoft,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${readings.length} lần',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: danger),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        for (final reading in shown)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: line)),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: danger, shape: BoxShape.circle),
                ),
                const SizedBox(width: 9),
                SizedBox(
                  width: 96,
                  child: Text(
                    '${_two(reading.timestamp.day)}/${_two(reading.timestamp.month)} · '
                    '${_two(reading.timestamp.hour)}:${_two(reading.timestamp.minute)}',
                    style: TextStyle(fontSize: 12.5, color: muted),
                  ),
                ),
                Expanded(
                  child: Text(
                    _metricLabels[reading.metric]!,
                    style: TextStyle(fontSize: 13, color: text),
                  ),
                ),
                Text(
                  '${_fmtValue(reading.metric, reading.value)} ${_metricUnits[reading.metric]}',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: danger),
                ),
              ],
            ),
          ),
        if (readings.length > maxItems && onViewAll != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: onViewAll,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                foregroundColor: AppColors.primaryText(isDark),
              ),
              child: Text(
                'Xem tất cả ${readings.length} lần',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ),
      ],
    );
  }
}

/// Khối nhận định ngắn gọn dựa trên trung bình và số lần vượt ngưỡng của chỉ số đang xem.
class HealthInsightCard extends StatelessWidget {
  final HealthReport report;
  final HealthMetric metric;

  const HealthInsightCard({
    super.key,
    required this.report,
    required this.metric,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = isDark ? Colors.white : AppColors.ink900;
    final muted = isDark ? AppColors.ink400 : AppColors.ink500;
    final unit = _metricUnits[metric]!;
    final average = report.current.averages[metric];
    final threshold = report.thresholds[metric];
    final abnormal = report.current.abnormal.of(metric);

    final rows = <Widget>[];

    if (average == null) {
      rows.add(_InsightRow(
        icon: AppIcons.health,
        color: muted,
        text: 'Chưa có dữ liệu ${_metricLabels[metric]!.toLowerCase()} trong kỳ này.',
        isDark: isDark,
      ));
    } else {
      final low = threshold?.normalLow;
      final high = threshold?.normalHigh;
      if (low != null && high != null) {
        final within = average >= low && average <= high;
        rows.add(_InsightRow(
          icon: within ? AppIcons.checkCircle : AppIcons.warning,
          color: within ? AppColors.successText(isDark) : AppColors.dangerText(isDark),
          text: 'Trung bình ${_fmtValue(metric, average)} $unit, '
              '${within ? 'nằm trong' : 'ngoài'} vùng bình thường '
              '(${_fmtValue(metric, low)}–${_fmtValue(metric, high)} $unit).',
          isDark: isDark,
        ));
      } else {
        rows.add(_InsightRow(
          icon: AppIcons.health,
          color: muted,
          text: 'Trung bình ${_fmtValue(metric, average)} $unit.',
          isDark: isDark,
        ));
      }
    }

    rows.add(_InsightRow(
      icon: abnormal == 0 ? AppIcons.checkCircle : AppIcons.warning,
      color: abnormal == 0 ? AppColors.successText(isDark) : AppColors.dangerText(isDark),
      text: abnormal == 0
          ? 'Không ghi nhận lần vượt ngưỡng nào.'
          : 'Ghi nhận $abnormal lần vượt ngưỡng.',
      isDark: isDark,
    ));

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      decoration: BoxDecoration(
        color: isDark ? AppColors.ink800 : AppColors.ink50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isDark ? AppColors.ink700 : AppColors.ink200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Nhận định trong kỳ',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: text),
          ),
          const SizedBox(height: 6),
          for (final row in rows) ...[
            row,
            const SizedBox(height: 5),
          ],
        ],
      ),
    );
  }
}

class _InsightRow extends StatelessWidget {
  final FaIconData icon;
  final Color color;
  final String text;
  final bool isDark;

  const _InsightRow({
    required this.icon,
    required this.color,
    required this.text,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final body = isDark ? AppColors.ink300 : AppColors.ink600;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: AppIcon(icon, size: 13, color: color),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 11.5, height: 1.45, color: body),
          ),
        ),
      ],
    );
  }
}
