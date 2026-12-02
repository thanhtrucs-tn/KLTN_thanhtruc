import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_icons.dart';
import '../common/app_icon.dart';

/// Trạng thái biểu cảm của mascot.
enum MascotMood {
  /// Chờ: bồng bềnh, thở nhẹ, thỉnh thoảng vẫy tay rồi cười.
  idle,

  /// Đang nghĩ câu trả lời: nghiêng đầu lắc lư nhanh hơn.
  thinking,
}

/// Mascot chuyển động cho màn Chat AI.
///
/// - Bồng bềnh lên xuống, "thở" (phồng xẹp nhẹ), lắc lư, có bóng và quầng sáng dưới chân.
/// - Cứ vài giây lại đổi sang ảnh vẫy tay / cười rồi quay lại, kèm một cú nhún.
/// - Chạm vào mascot: nhảy lên, cười và thả vài trái tim bay lên.
/// - Tôn trọng cài đặt "giảm chuyển động" của hệ thống (đứng yên khi bật).
class LivelyMascot extends StatefulWidget {
  final double height;
  final MascotMood mood;

  /// Vẽ quầng sáng xanh phía sau (tắt khi đặt trên nền màu như banner Trang chủ).
  final bool glow;

  const LivelyMascot({
    super.key,
    this.height = 200,
    this.mood = MascotMood.idle,
    this.glow = true,
  });

  @override
  State<LivelyMascot> createState() => _LivelyMascotState();
}

class _LivelyMascotState extends State<LivelyMascot>
    with TickerProviderStateMixin {
  static const _wave = 'assets/mascot/mascot_wave.png';
  static const _happy = 'assets/mascot/mascot_happy.png';

  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  )..repeat();
  late final AnimationController _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  late final AnimationController _hearts = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  String _asset = _wave;
  Timer? _swap;
  Timer? _reset;

  @override
  void initState() {
    super.initState();
    // Vài giây đổi biểu cảm một lần: cười + nhún nhẹ, rồi quay lại vẫy tay.
    _swap = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _cheer(hearts: false),
    );
  }

  void _cheer({required bool hearts}) {
    if (!mounted || widget.mood == MascotMood.thinking) return;
    setState(() => _asset = _happy);
    _hop.forward(from: 0);
    if (hearts) _hearts.forward(from: 0);
    _reset?.cancel();
    _reset = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _asset = _wave);
    });
  }

  @override
  void dispose() {
    _swap?.cancel();
    _reset?.cancel();
    _loop.dispose();
    _hop.dispose();
    _hearts.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    final h = widget.height;
    final thinking = widget.mood == MascotMood.thinking;
    final image = Image.asset(_asset, height: h, gaplessPlayback: true);

    if (reduce) {
      return SizedBox(
        height: h,
        child: Center(child: image),
      );
    }

    return Semantics(
      label: 'Mascot trợ lý SOS Care',
      child: GestureDetector(
        onTap: () => _cheer(hearts: true),
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          height: h * 1.18,
          width: h * 1.2,
          child: AnimatedBuilder(
            animation: Listenable.merge([_loop, _hop, _hearts]),
            builder: (context, _) {
              final t = math.sin(_loop.value * 2 * math.pi); // -1..1, chậm
              final fast = math.sin(
                _loop.value * 2 * math.pi * (thinking ? 3 : 1),
              );
              // Cú nhún: parabol 0 → 1 → 0 theo tiến độ _hop.
              final p = _hop.value;
              final hop = math.sin(p * math.pi) * (1 - p * 0.3);
              final bob = -t * h * 0.03 - hop * h * 0.12;
              // "Thở": phồng/xẹp ngược nhau, neo ở chân.
              final breathe = 1 + t * 0.018;
              final squash = 1 - hop * 0.04;
              final tilt = thinking ? fast * 0.09 : t * 0.03;

              return Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  // Quầng sáng nhịp theo hơi thở.
                  if (widget.glow)
                    Positioned(
                      bottom: h * 0.06,
                      child: Container(
                        width: h * (0.95 + t * 0.03),
                        height: h * (0.95 + t * 0.03),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.royalSoft.withValues(
                            alpha: 0.55 + t * 0.08,
                          ),
                        ),
                      ),
                    ),
                  // Bóng dưới chân co giãn theo độ cao.
                  if (widget.glow)
                    Positioned(
                      bottom: h * 0.07,
                      child: Opacity(
                        opacity: (0.22 + (t + hop * 2) * -0.06).clamp(
                          0.08,
                          0.3,
                        ),
                        child: Container(
                          width: h * (0.42 - bob / h * 0.9),
                          height: h * 0.07,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.softInkMuted,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    bottom: h * 0.1,
                    child: Transform.translate(
                      offset: Offset(0, bob),
                      child: Transform(
                        alignment: Alignment.bottomCenter,
                        transform: Matrix4.identity()
                          ..rotateZ(tilt)
                          ..scaleByDouble(
                            breathe / squash,
                            squash * (2 - breathe),
                            1,
                            1,
                          ),
                        child: image,
                      ),
                    ),
                  ),
                  ..._heartsLayer(h),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// Ba trái tim bay lên và mờ dần sau khi chạm vào mascot.
  List<Widget> _heartsLayer(double h) {
    final v = _hearts.value;
    if (v == 0 || v == 1) return const [];
    const dx = [-0.22, 0.0, 0.22];
    const delay = [0.0, 0.15, 0.3];
    return [
      for (var i = 0; i < 3; i++)
        Builder(
          builder: (context) {
            final local = ((v - delay[i]) / (1 - delay[i])).clamp(0.0, 1.0);
            if (local == 0) return const SizedBox.shrink();
            return Positioned(
              bottom: h * (0.55 + local * 0.5),
              left: h * 0.6 + h * dx[i] + math.sin(local * 6 + i) * 6 - 9,
              child: Opacity(
                opacity: (1 - local).clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: 0.7 + local * 0.5,
                  child: AppIcon(
                    AppIcons.heart,
                    size: 18,
                    color: AppColors.danger.withValues(alpha: 0.85),
                  ),
                ),
              ),
            );
          },
        ),
    ];
  }
}

/// Dòng "đang trả lời": mascot nhỏ lắc lư cạnh ba chấm nhảy.
class MascotTyping extends StatefulWidget {
  final String label;
  const MascotTyping({super.key, required this.label});

  @override
  State<MascotTyping> createState() => _MascotTypingState();
}

class _MascotTypingState extends State<MascotTyping>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduce = MediaQuery.of(context).disableAnimations;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final s = math.sin(_c.value * 2 * math.pi);
        return Row(
          children: [
            Transform.translate(
              offset: Offset(0, reduce ? 0 : -s.abs() * 3),
              child: Transform.rotate(
                angle: reduce ? 0 : s * 0.12,
                child: Image.asset('assets/mascot/mascot_head.png', height: 30),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              widget.label,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(width: 4),
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.only(left: 3, top: 6),
                child: Transform.translate(
                  offset: Offset(
                    0,
                    reduce
                        ? 0
                        : -math.max(
                                0,
                                math.sin((_c.value - i * 0.14) * 2 * math.pi),
                              ) *
                              5,
                  ),
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: scheme.onSurfaceVariant,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Hiện phần tử với hiệu ứng nảy (phóng từ 0 lên 1, đàn hồi). Dùng cho avatar mascot ở tin nhắn mới.
class PopIn extends StatelessWidget {
  final Widget child;
  const PopIn({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 550),
      curve: Curves.elasticOut,
      builder: (context, v, child) => Transform.scale(
        scale: v,
        alignment: Alignment.bottomLeft,
        child: child,
      ),
      child: child,
    );
  }
}
