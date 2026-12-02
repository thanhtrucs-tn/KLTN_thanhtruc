import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';

/// Vòng đo bước chân dạng cung 240° (hở ở phía dưới). [progress] từ 0 đến 1 (vượt 1 thì đầy vòng).
class StepGauge extends StatelessWidget {
  final double progress;
  final double size;
  final Widget child;

  const StepGauge({
    super.key,
    required this.progress,
    required this.child,
    this.size = 230,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: size,
      height: size * 0.88,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) => CustomPaint(
          painter: _GaugePainter(
            value: value,
            track: isDark
                ? AppColors.ink700
                : AppColors.royalSoft.withValues(alpha: 0.7),
            bar: isDark ? AppColors.primary : AppColors.royal,
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double value;
  final Color track;
  final Color bar;
  _GaugePainter({required this.value, required this.track, required this.bar});

  static const double _start = 150 * math.pi / 180;
  static const double _sweep = 240 * math.pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 20.0;
    final side = math.min(size.width, size.height / 0.88);
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, side / 2),
      width: side - stroke,
      height: side - stroke,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, _start, _sweep, false, paint..color = track);
    if (value > 0) {
      canvas.drawArc(rect, _start, _sweep * value, false, paint..color = bar);
    }
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.value != value || old.track != track || old.bar != bar;
}

/// Một nhãn trục X: vị trí [x] trong [0, 1] và chữ.
typedef AxisLabel = (double x, String text);

/// Biểu đồ đường mượt. [xs] là vị trí (0..1) của từng điểm, [ys] là giá trị tương ứng.
/// Điểm cuối được đánh dấu bằng vòng tròn rỗng. [yMax] là giá trị lớn nhất của trục Y.
class StepLineChart extends StatelessWidget {
  final List<double> xs;
  final List<double> ys;
  final double yMax;
  final List<AxisLabel> xLabels;
  final String Function(double) yFormat;
  final int highlightLabel;
  final double height;

  const StepLineChart({
    super.key,
    required this.xs,
    required this.ys,
    required this.yMax,
    required this.xLabels,
    required this.yFormat,
    this.highlightLabel = -1,
    this.height = 150,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _LinePainter(
          xs: xs,
          ys: ys,
          yMax: yMax,
          labels: xLabels,
          yFormat: yFormat,
          highlight: highlightLabel,
          line: isDark ? AppColors.primary : AppColors.royal,
          grid: isDark ? AppColors.ink700 : AppColors.softLine,
          text: isDark ? AppColors.ink400 : AppColors.softInkMuted,
          dot: isDark ? AppColors.ink900 : AppColors.white,
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  final List<double> xs, ys;
  final double yMax;
  final List<AxisLabel> labels;
  final String Function(double) yFormat;
  final int highlight;
  final Color line, grid, text, dot;

  _LinePainter({
    required this.xs,
    required this.ys,
    required this.yMax,
    required this.labels,
    required this.yFormat,
    required this.highlight,
    required this.line,
    required this.grid,
    required this.text,
    required this.dot,
  });

  void _label(
    Canvas c,
    String t,
    Offset at, {
    bool center = false,
    bool bold = false,
    Color? color,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: t,
        style: TextStyle(
          fontSize: 11,
          color: color ?? text,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    c.drawText(tp, center ? at - Offset(tp.width / 2, 0) : at);
  }

  @override
  void paint(Canvas canvas, Size size) {
    const left = 34.0, bottom = 22.0, top = 6.0, right = 10.0;
    final w = size.width - left - right;
    final h = size.height - bottom - top;
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final v = yMax * i / 3;
      final y = top + h - (v / yMax) * h;
      canvas.drawLine(
        Offset(left, y),
        Offset(size.width - right, y),
        gridPaint,
      );
      _label(canvas, yFormat(v), Offset(0, y - 7));
    }
    for (var i = 0; i < labels.length; i++) {
      final l = labels[i];
      _label(
        canvas,
        l.$2,
        Offset(left + l.$1 * w, size.height - 15),
        center: true,
        bold: i == highlight,
        color: i == highlight ? line : null,
      );
    }
    if (ys.length < 2) return;

    final pts = [
      for (var i = 0; i < ys.length; i++)
        Offset(left + xs[i] * w, top + h - (ys[i].clamp(0, yMax) / yMax) * h),
    ];
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final mid = (pts[i - 1].dx + pts[i].dx) / 2;
      path.cubicTo(mid, pts[i - 1].dy, mid, pts[i].dy, pts[i].dx, pts[i].dy);
    }
    final fill = Path.from(path)
      ..lineTo(pts.last.dx, top + h)
      ..lineTo(pts.first.dx, top + h)
      ..close();
    canvas.drawPath(fill, Paint()..color = line.withValues(alpha: 0.08));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..color = line,
    );
    canvas.drawCircle(pts.last, 5, Paint()..color = dot);
    canvas.drawCircle(
      pts.last,
      5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = line,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.xs != xs || old.ys != ys || old.yMax != yMax || old.line != line;
}

extension on Canvas {
  void drawText(TextPainter tp, Offset at) => tp.paint(this, at);
}
