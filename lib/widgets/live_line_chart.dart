import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../utils/app_colors.dart';
import '../utils/app_icons.dart';
import 'app_icon.dart';

/// Biểu đồ đường realtime: mỗi [interval] lấy mẫu giá trị hiện tại và đẩy vào
/// bộ đệm cuộn [maxPoints] điểm.
///
/// [simulate] = true: thêm nhiễu quanh [value] để demo khi chưa có luồng dữ liệu
/// thật (hiện nhãn "MÔ PHỎNG" trên biểu đồ).
class LiveLineChart extends StatefulWidget {
  final FaIconData icon;
  final Color iconColor;
  final String label;
  final String unit;
  final double value;
  final int decimals;
  final double normalMin;
  final double normalMax;
  final double jitter;
  final bool isOffline;
  final bool simulate;
  final int maxPoints;
  final Duration interval;

  const LiveLineChart({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.unit,
    required this.value,
    required this.normalMin,
    required this.normalMax,
    this.decimals = 0,
    this.jitter = 3,
    this.isOffline = false,
    this.simulate = false,
    this.maxPoints = 30,
    this.interval = const Duration(seconds: 1),
  });

  @override
  State<LiveLineChart> createState() => _LiveLineChartState();
}

class _LiveLineChartState extends State<LiveLineChart> {
  final _rng = Random();
  final List<double> _points = [];
  Timer? _timer;

  double _sample() {
    if (!widget.simulate) return widget.value;
    return widget.value + (_rng.nextDouble() * 2 - 1) * widget.jitter;
  }

  @override
  void initState() {
    super.initState();
    if (widget.simulate && !widget.isOffline) {
      for (var i = 0; i < widget.maxPoints - 1; i++) {
        _points.add(_sample());
      }
    }
    _tick();
    _timer = Timer.periodic(widget.interval, (_) => _tick());
  }

  void _tick() {
    if (!mounted || widget.isOffline) return;
    setState(() {
      _points.add(_sample());
      if (_points.length > widget.maxPoints) _points.removeAt(0);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasData = !widget.isOffline && _points.isNotEmpty;
    final current = hasData ? _points.last : null;
    final outOfRange = current != null && (current < widget.normalMin || current > widget.normalMax);
    final lineColor = outOfRange ? AppColors.danger : AppColors.primaryDeep;
    final textMuted = isDark ? AppColors.ink400 : AppColors.ink500;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.ink800 : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? AppColors.ink700 : AppColors.ink200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIcon(widget.icon, color: widget.iconColor, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(widget.label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: textMuted)),
              ),
              if (widget.simulate)
                Text('MÔ PHỎNG', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.8, color: textMuted)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                current == null ? '--' : current.toStringAsFixed(widget.decimals),
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: outOfRange ? AppColors.dangerText(isDark) : (isDark ? Colors.white : AppColors.ink800),
                ),
              ),
              const SizedBox(width: 4),
              Text(widget.unit, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: textMuted)),
              if (outOfRange) ...[
                const SizedBox(width: 10),
                Text('BẤT THƯỜNG', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.dangerText(isDark))),
              ],
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 110,
            width: double.infinity,
            child: hasData
                ? CustomPaint(
                    painter: _LinePainter(
                      points: List.of(_points),
                      maxPoints: widget.maxPoints,
                      normalMin: widget.normalMin,
                      normalMax: widget.normalMax,
                      decimals: widget.decimals,
                      lineColor: lineColor,
                      gridColor: isDark ? AppColors.ink700 : AppColors.ink100,
                      bandColor: AppColors.success.withValues(alpha: isDark ? 0.10 : 0.16),
                      labelColor: textMuted,
                    ),
                  )
                : Center(child: Text('Thiết bị ngoại tuyến', style: TextStyle(fontSize: 13, color: textMuted))),
          ),
        ],
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  final List<double> points;
  final int maxPoints;
  final double normalMin;
  final double normalMax;
  final int decimals;
  final Color lineColor;
  final Color gridColor;
  final Color bandColor;
  final Color labelColor;

  _LinePainter({
    required this.points,
    required this.maxPoints,
    required this.normalMin,
    required this.normalMax,
    required this.decimals,
    required this.lineColor,
    required this.gridColor,
    required this.bandColor,
    required this.labelColor,
  });

  void _label(Canvas canvas, String text, double y) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontSize: 10, color: labelColor)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(0, y - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 34.0;
    final w = size.width - leftPad;
    final h = size.height;

    var lo = min(points.reduce(min), normalMin);
    var hi = max(points.reduce(max), normalMax);
    final span = max(hi - lo, 1e-6);
    lo -= span * 0.1;
    hi += span * 0.1;

    double yOf(double v) => h - (v - lo) / (hi - lo) * h;
    // Điểm mới nhất luôn nằm sát mép phải, dữ liệu cũ trôi sang trái.
    double xOf(int i) => leftPad + w - (points.length - 1 - i) * (w / (maxPoints - 1));

    canvas.drawRect(
      Rect.fromLTRB(leftPad, yOf(normalMax), size.width, yOf(normalMin)),
      Paint()..color = bandColor,
    );

    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (final v in [lo + (hi - lo) * 0.1, (lo + hi) / 2, hi - (hi - lo) * 0.1]) {
      final y = yOf(v);
      canvas.drawLine(Offset(leftPad, y), Offset(size.width, y), grid);
      _label(canvas, v.toStringAsFixed(decimals), y);
    }

    final path = Path()..moveTo(xOf(0), yOf(points[0]));
    for (var i = 1; i < points.length; i++) {
      final mx = (xOf(i - 1) + xOf(i)) / 2;
      final my = (yOf(points[i - 1]) + yOf(points[i])) / 2;
      path.quadraticBezierTo(xOf(i - 1), yOf(points[i - 1]), mx, my);
    }
    path.lineTo(xOf(points.length - 1), yOf(points.last));

    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(Offset(xOf(points.length - 1), yOf(points.last)), 4, Paint()..color = lineColor);
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => true;
}
