import 'package:flutter/material.dart';

/// Hiện phần tử bằng cách trượt nhẹ từ dưới lên và hiện dần. [delay] để các khối
/// hiện lần lượt (so le). Chỉ chạy một lần khi widget được tạo. Tôn trọng cài đặt
/// "giảm chuyển động" (hiện luôn, không hiệu ứng).
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offset;

  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 420),
    this.offset = 18,
  });

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutCubic,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.of(context).disableAnimations) {
      _c.value = 1;
    } else if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      Future.delayed(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _curve.value,
        child: Transform.translate(
          offset: Offset(0, (1 - _curve.value) * widget.offset),
          child: child,
        ),
      ),
    );
  }
}

/// Vòng sóng lan ra quanh [child] kèm nhấp nháy nhẹ, dùng cho trạng thái cần chú ý
/// (khẩn cấp: nhanh, cảnh báo: chậm). [active] = false thì đứng yên, không tốn tài nguyên.
class PulseRing extends StatefulWidget {
  final Widget child;
  final Color color;
  final bool active;
  final Duration period;
  final double size;

  const PulseRing({
    super.key,
    required this.child,
    required this.color,
    required this.size,
    this.active = true,
    this.period = const Duration(milliseconds: 1200),
  });

  @override
  State<PulseRing> createState() => _PulseRingState();
}

class _PulseRingState extends State<PulseRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.period,
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat();
  }

  @override
  void didUpdateWidget(PulseRing old) {
    super.didUpdateWidget(old);
    _c.duration = widget.period;
    if (widget.active && !_c.isAnimating) {
      _c.repeat();
    } else if (!widget.active && _c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    if (!widget.active || reduce) {
      return SizedBox.square(
        dimension: widget.size,
        child: Center(child: widget.child),
      );
    }
    return SizedBox.square(
      dimension: widget.size * 1.5,
      child: AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final v = _c.value;
          return Stack(
            alignment: Alignment.center,
            children: [
              Transform.scale(
                scale: 1 + v * 0.5,
                child: Opacity(
                  opacity: (1 - v) * 0.55,
                  child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: widget.color, width: 3),
                    ),
                  ),
                ),
              ),
              // Nhấp nháy: sáng dần rồi mờ bớt theo nhịp.
              Opacity(
                opacity: 0.62 + 0.38 * (1 - (v * 2 - 1).abs()),
                child: child,
              ),
            ],
          );
        },
      ),
    );
  }
}
