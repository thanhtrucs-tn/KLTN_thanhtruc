import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/health_api_service.dart';
import '../utils/app_colors.dart';

/// Một điểm dữ liệu của biểu đồ sức khỏe (một giờ / ngày / tuần).
class HealthChartPoint {
  final String label;
  final double? avg;
  final double? min;
  final double? max;

  /// Số lần vượt ngưỡng trong mốc này (do backend tính).
  final int abnormal;
  final DateTime? time;

  const HealthChartPoint({
    required this.label,
    required this.avg,
    this.min,
    this.max,
    this.abnormal = 0,
    this.time,
  });
}

/// Biểu đồ đường cho màn "Theo dõi sức khỏe".
///
/// Vẽ đường trung bình, dải min–max, vùng bình thường và ngưỡng bất thường do
/// backend trả về. Chạm / kéo ngang để xem giá trị từng mốc.
class HealthLineChart extends StatefulWidget {
  final List<HealthChartPoint> points;
  final HealthThreshold? threshold;
  final String unit;
  final Color lineColor;
  final double height;

  const HealthLineChart({
    super.key,
    required this.points,
    required this.threshold,
    required this.unit,
    required this.lineColor,
    this.height = 226,
  });

  @override
  State<HealthLineChart> createState() => _HealthLineChartState();
}

class _HealthLineChartState extends State<HealthLineChart> {
  int? _selected;

  @override
  void initState() {
    super.initState();
    _selected = _defaultSelected();
  }

  @override
  void didUpdateWidget(covariant HealthLineChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Dữ liệu đổi kỳ / đổi chỉ số thì chọn lại điểm bất thường mặc định.
    if (oldWidget.points.length != widget.points.length ||
        oldWidget.threshold != widget.threshold ||
        oldWidget.unit != widget.unit) {
      _selected = _defaultSelected();
    }
  }

  /// Chọn sẵn điểm bất thường cuối cùng để tooltip hiện ngay khi mở màn.
  int? _defaultSelected() {
    for (var i = widget.points.length - 1; i >= 0; i--) {
      if (_isAbnormal(widget.points[i])) return i;
    }
    return null;
  }

  bool _isAbnormal(HealthChartPoint point) {
    if (point.abnormal > 0) return true;
    final threshold = widget.threshold;
    final value = point.avg;
    if (threshold == null || value == null) return false;
    if (threshold.low != null && value < threshold.low!) return true;
    if (threshold.high != null &&
        (threshold.highInclusive ? value >= threshold.high! : value > threshold.high!)) {
      return true;
    }
    return false;
  }

  void _selectAt(Offset local, double width) {
    if (widget.points.isEmpty) return;
    const left = _HealthLineChartPainter.leftPad;
    final right = width - _HealthLineChartPainter.rightPad;
    final plotWidth = right - left;
    if (widget.points.length == 1 || plotWidth <= 0) {
      setState(() => _selected = 0);
      return;
    }
    final step = plotWidth / (widget.points.length - 1);
    final index = ((local.dx - left) / step).round();
    setState(() => _selected = math.max(0, math.min(widget.points.length - 1, index)));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fontFamily = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) => _selectAt(details.localPosition, width),
          onHorizontalDragStart: (details) => _selectAt(details.localPosition, width),
          onHorizontalDragUpdate: (details) => _selectAt(details.localPosition, width),
          child: SizedBox(
            height: widget.height,
            width: double.infinity,
            child: CustomPaint(
              painter: _HealthLineChartPainter(
                points: widget.points,
                threshold: widget.threshold,
                unit: widget.unit,
                lineColor: widget.lineColor,
                isDark: isDark,
                selected: _selected,
                fontFamily: fontFamily,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HealthLineChartPainter extends CustomPainter {
  static const double leftPad = 34;
  static const double rightPad = 6;
  static const double topPad = 8;
  static const double bottomPad = 22;

  final List<HealthChartPoint> points;
  final HealthThreshold? threshold;
  final String unit;
  final Color lineColor;
  final bool isDark;
  final int? selected;
  final String? fontFamily;

  _HealthLineChartPainter({
    required this.points,
    required this.threshold,
    required this.unit,
    required this.lineColor,
    required this.isDark,
    required this.selected,
    required this.fontFamily,
  });

  Color get _muted => isDark ? AppColors.ink400 : AppColors.ink500;
  Color get _grid => isDark ? AppColors.ink700 : AppColors.ink100;
  Color get _danger => AppColors.dangerText(isDark);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final plotLeft = leftPad;
    final plotRight = size.width - rightPad;
    final plotTop = topPad;
    final plotBottom = size.height - bottomPad;
    final plotWidth = plotRight - plotLeft;
    final plotHeight = plotBottom - plotTop;
    if (plotWidth <= 0 || plotHeight <= 0) return;

    final domain = _domain();
    final yMin = domain.$1;
    final yMax = domain.$2;

    double yOf(double value) =>
        plotBottom - (value - yMin) / (yMax - yMin) * plotHeight;
    double xOf(int index) => points.length == 1
        ? (plotLeft + plotRight) / 2
        : plotLeft + index * plotWidth / (points.length - 1);

    final normalFill = isDark
        ? AppColors.successDeep.withValues(alpha: 0.18)
        : AppColors.successSoft;

    // Vùng bình thường
    final normalLow = threshold?.normalLow;
    final normalHigh = threshold?.normalHigh;
    if (normalLow != null && normalHigh != null) {
      final top = yOf(math.max(normalLow, normalHigh));
      final bottom = yOf(math.min(normalLow, normalHigh));
      canvas.drawRect(
        Rect.fromLTRB(plotLeft, top, plotRight, bottom),
        Paint()..color = normalFill,
      );
    }

    // Ngưỡng bất thường (nét đứt)
    if (threshold != null) {
      if (threshold!.high != null) {
        _drawDashedLine(
          canvas,
          Offset(plotLeft, yOf(threshold!.high!)),
          Offset(plotRight, yOf(threshold!.high!)),
          Paint()
            ..color = _danger.withValues(alpha: 0.45)
            ..strokeWidth = 1,
        );
      }
      if (threshold!.low != null) {
        _drawDashedLine(
          canvas,
          Offset(plotLeft, yOf(threshold!.low!)),
          Offset(plotRight, yOf(threshold!.low!)),
          Paint()
            ..color = _danger.withValues(alpha: 0.30)
            ..strokeWidth = 1,
        );
      }
    }

    // Lưới ngang + nhãn trục Y
    final step = _niceStep(yMax - yMin);
    final first = (yMin / step).ceil() * step;
    for (var value = first; value <= yMax + 0.0001; value += step) {
      final y = yOf(value);
      canvas.drawLine(
        Offset(plotLeft, y),
        Offset(plotRight, y),
        Paint()
          ..color = _grid
          ..strokeWidth = 1,
      );
      _paintText(
        canvas,
        _formatAxis(value),
        Offset(plotLeft - 6, y),
        color: _muted,
        fontSize: 9.5,
        anchorRight: true,
        centerY: true,
      );
    }

    // Dải min–max
    final spacing = points.length > 1 ? plotWidth / (points.length - 1) : plotWidth;
    final bandWidth = math.min(6.0, math.max(2.0, spacing * 0.35));
    final bandPaint = Paint()
      ..color = lineColor.withValues(alpha: 0.35)
      ..strokeWidth = bandWidth
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      if (point.min == null || point.max == null) continue;
      canvas.drawLine(
        Offset(xOf(i), yOf(point.min!)),
        Offset(xOf(i), yOf(point.max!)),
        bandPaint,
      );
    }

    // Đường trung bình + vùng tô, chia đoạn liên tục để chịu được điểm thiếu dữ liệu
    final segments = <List<int>>[];
    var current = <int>[];
    for (var i = 0; i < points.length; i++) {
      if (points[i].avg == null) {
        if (current.isNotEmpty) {
          segments.add(current);
          current = [];
        }
      } else {
        current.add(i);
      }
    }
    if (current.isNotEmpty) segments.add(current);

    final areaRect = Rect.fromLTRB(plotLeft, plotTop, plotRight, plotBottom);
    for (final segment in segments) {
      if (segment.length < 2) continue;
      final line = Path()..moveTo(xOf(segment.first), yOf(points[segment.first].avg!));
      for (var k = 1; k < segment.length; k++) {
        line.lineTo(xOf(segment[k]), yOf(points[segment[k]].avg!));
      }
      final area = Path.from(line)
        ..lineTo(xOf(segment.last), plotBottom)
        ..lineTo(xOf(segment.first), plotBottom)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              lineColor.withValues(alpha: 0.28),
              lineColor.withValues(alpha: 0.02),
            ],
          ).createShader(areaRect),
      );
      canvas.drawPath(
        line,
        Paint()
          ..color = lineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // Điểm dữ liệu
    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final value = point.avg;
      if (value == null) continue;
      final center = Offset(xOf(i), yOf(value));
      if (_isAbnormal(point)) {
        canvas.drawCircle(center, 4.6, Paint()..color = _danger);
        canvas.drawCircle(
          center,
          4.6,
          Paint()
            ..color = isDark ? AppColors.ink900 : Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      } else {
        canvas.drawCircle(
          center,
          3.4,
          Paint()..color = isDark ? AppColors.ink800 : Colors.white,
        );
        canvas.drawCircle(
          center,
          3.4,
          Paint()
            ..color = lineColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }

    // Điểm đang chọn + tooltip
    final selectedIndex = selected;
    if (selectedIndex != null &&
        selectedIndex >= 0 &&
        selectedIndex < points.length &&
        points[selectedIndex].avg != null) {
      final center = Offset(xOf(selectedIndex), yOf(points[selectedIndex].avg!));
      _drawDashedLine(
        canvas,
        Offset(center.dx, plotTop),
        Offset(center.dx, plotBottom),
        Paint()
          ..color = _danger.withValues(alpha: 0.18)
          ..strokeWidth = 1,
      );
      _paintTooltip(canvas, size, center, points[selectedIndex]);
    }

    // Nhãn trục X
    for (final i in _labelIndices(points.length)) {
      _paintText(
        canvas,
        points[i].label,
        Offset(xOf(i), plotBottom + 6),
        color: _muted,
        fontSize: 9.5,
        centerX: true,
        maxWidth: size.width,
      );
    }
  }

  bool _isAbnormal(HealthChartPoint point) {
    if (point.abnormal > 0) return true;
    final value = point.avg;
    if (threshold == null || value == null) return false;
    if (threshold!.low != null && value < threshold!.low!) return true;
    if (threshold!.high != null &&
        (threshold!.highInclusive ? value >= threshold!.high! : value > threshold!.high!)) {
      return true;
    }
    return false;
  }

  (double, double) _domain() {
    final values = <double>[];
    for (final point in points) {
      for (final value in [point.avg, point.min, point.max]) {
        if (value != null) values.add(value);
      }
    }
    final t = threshold;
    if (t != null) {
      for (final value in [t.low, t.high, t.normalLow, t.normalHigh]) {
        if (value != null) values.add(value);
      }
    }
    if (values.isEmpty) return (0, 100);

    var low = values.reduce(math.min);
    var high = values.reduce(math.max);
    if (high - low < 1) {
      low -= 1;
      high += 1;
    }
    final padding = (high - low) * 0.12;
    var min = (low - padding).floorToDouble();
    var max = (high + padding).ceilToDouble();
    if (unit == '%') {
      min = math.max(0.0, min);
      max = math.min(100.0, max);
    }
    if (max - min < 1) max = min + 1;
    return (min, max);
  }

  double _niceStep(double span) {
    if (span <= 0) return 1;
    final raw = span / 5;
    final power = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final normalized = raw / power;
    final nice = normalized <= 1
        ? 1.0
        : normalized <= 2
            ? 2.0
            : normalized <= 5
                ? 5.0
                : 10.0;
    return nice * power;
  }

  String _formatAxis(double value) {
    if ((value - value.roundToDouble()).abs() < 0.0001) {
      return value.toStringAsFixed(0);
    }
    return value.toStringAsFixed(1);
  }

  String _formatValue(double value) {
    return unit == '°C' ? value.toStringAsFixed(1) : value.round().toString();
  }

  List<int> _labelIndices(int length) {
    if (length <= 8) return List<int>.generate(length, (i) => i);
    final indices = <int>{0, length - 1};
    for (var k = 1; k <= 3; k++) {
      indices.add(((length - 1) * k / 4).round());
    }
    return indices.toList()..sort();
  }

  void _paintTooltip(Canvas canvas, Size size, Offset anchor, HealthChartPoint point) {
    final value = _formatValue(point.avg!);
    final text = unit.isEmpty ? '${point.label} · $value' : '${point.label} · $value $unit';
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: _danger,
          fontFamily: fontFamily,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    const padH = 8.0;
    const padV = 6.0;
    final width = painter.width + padH * 2;
    final height = painter.height + padV * 2;

    var left = anchor.dx + 10;
    if (left + width > size.width - 2) left = anchor.dx - width - 10;
    left = left.clamp(2.0, math.max(2.0, size.width - width - 2)).toDouble();

    var top = anchor.dy - height - 8;
    if (top < 2) top = anchor.dy + 10;
    top = top.clamp(2.0, math.max(2.0, size.height - height - 2)).toDouble();

    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, width, height),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      rect,
      Paint()..color = isDark ? AppColors.ink800 : Colors.white,
    );
    canvas.drawRRect(
      rect,
      Paint()
        ..color = _danger.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    painter.paint(canvas, Offset(left + padH, top + padV));
  }

  void _drawDashedLine(Canvas canvas, Offset from, Offset to, Paint paint) {
    final total = (to - from).distance;
    if (total <= 0) return;
    const dash = 4.0;
    const gap = 4.0;
    final direction = (to - from) / total;
    var distance = 0.0;
    while (distance < total) {
      final end = math.min(distance + dash, total);
      canvas.drawLine(from + direction * distance, from + direction * end, paint);
      distance += dash + gap;
    }
  }

  void _paintText(
    Canvas canvas,
    String text,
    Offset position, {
    required Color color,
    required double fontSize,
    bool centerX = false,
    bool centerY = false,
    bool anchorRight = false,
    double? maxWidth,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: fontSize, color: color, fontFamily: fontFamily),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    var dx = position.dx;
    var dy = position.dy;
    if (centerX) dx -= painter.width / 2;
    if (anchorRight) dx -= painter.width;
    if (centerY) dy -= painter.height / 2;
    if (maxWidth != null) {
      dx = dx.clamp(0.0, math.max(0.0, maxWidth - painter.width)).toDouble();
    }
    painter.paint(canvas, Offset(dx, dy));
  }

  @override
  bool shouldRepaint(covariant _HealthLineChartPainter oldDelegate) => true;
}

/// Sparkline nhỏ trong các thẻ tổng hợp.
class HealthSparkline extends StatelessWidget {
  final List<double> values;
  final Color color;
  final double height;

  const HealthSparkline({
    super.key,
    required this.values,
    required this.color,
    this.height = 14,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SparklinePainter(values: values, color: color),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> values;
  final Color color;

  _SparklinePainter({required this.values, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0 || size.height <= 0) return;
    if (values.length == 1) {
      canvas.drawLine(
        Offset(0, size.height / 2),
        Offset(size.width, size.height / 2),
        Paint()
          ..color = color
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round,
      );
      return;
    }

    var low = values.reduce(math.min);
    var high = values.reduce(math.max);
    if (high - low < 0.0001) {
      high = low + 1;
    }

    double xOf(int i) => i * size.width / (values.length - 1);
    double yOf(double value) =>
        size.height - 2 - (value - low) / (high - low) * (size.height - 4);

    final path = Path()..moveTo(xOf(0), yOf(values.first));
    for (var i = 1; i < values.length; i++) {
      path.lineTo(xOf(i), yOf(values[i]));
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}
