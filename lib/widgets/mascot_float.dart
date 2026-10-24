import 'dart:math';
import 'package:flutter/material.dart';

/// Mascot trợ lý AI bay lơ lửng: nhấp nhô lên xuống, nghiêng nhẹ, kèm bóng dưới sàn co giãn.
class MascotFloat extends StatefulWidget {
  final String asset;
  final double height;
  final double amplitude;
  final bool shadow;
  final Duration period;

  const MascotFloat({
    super.key,
    required this.asset,
    required this.height,
    this.amplitude = 8,
    this.shadow = true,
    this.period = const Duration(milliseconds: 3200),
  });

  @override
  State<MascotFloat> createState() => _MascotFloatState();
}

class _MascotFloatState extends State<MascotFloat> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.period)..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shadowH = widget.height * 0.08;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = sin(_c.value * 2 * pi); // -1..1
        return SizedBox(
          height: widget.height + widget.amplitude * 2 + (widget.shadow ? shadowH : 0),
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Transform.translate(
                offset: Offset(0, widget.amplitude - t * widget.amplitude),
                child: Transform.rotate(angle: t * 0.025, child: child),
              ),
              if (widget.shadow)
                Positioned(
                  bottom: 0,
                  child: Opacity(
                    opacity: 0.22 - t * 0.08,
                    child: Container(
                      width: widget.height * (0.42 - t * 0.06),
                      height: shadowH,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFF3B5A7A),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
      child: Image.asset(widget.asset, height: widget.height),
    );
  }
}
