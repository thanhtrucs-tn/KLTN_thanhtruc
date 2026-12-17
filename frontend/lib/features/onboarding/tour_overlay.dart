import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/l10n/localization.dart';
import '../../theme/app_colors.dart';
import 'tour_controller.dart';

/// Lớp hướng dẫn phủ lên toàn khung chính: làm tối màn hình, chừa một ô sáng quanh nút thật,
/// có con trỏ trượt tới nút và bong bóng giải thích. Đặt trong Stack của MainShell, phía trên Scaffold.
/// Không hoạt động thì không vẽ gì và không chặn thao tác.
class TourOverlay extends StatelessWidget {
  const TourOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final c = TourController.instance;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        // Đang chạy hướng dẫn mà bấm Back hệ thống thì đóng hướng dẫn thay vì thoát app.
        return PopScope(
          canPop: !c.active,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) c.finish();
          },
          child: c.active ? _Layer(controller: c) : const SizedBox.shrink(),
        );
      },
    );
  }
}

class _Layer extends StatelessWidget {
  const _Layer({required this.controller});
  final TourController controller;

  static const _dim = AppColors.tourDim;
  static const _pad = 6.0;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final media = MediaQuery.of(context);
    final size = media.size;
    final reduce = media.disableAnimations;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Ô sáng: nút ở bước đang chỉ; bước giới thiệu/kết thúc thì ô rỗng giữa màn hình (tối toàn bộ).
    final target = c.hole;
    final hole =
        target ??
        Rect.fromCenter(center: size.center(Offset.zero), width: 0, height: 0);
    final cursorAt = target == null
        ? Offset(size.width * 0.62, size.height * 0.58)
        : Offset(
            target.left + target.width * 0.58,
            target.top + target.height * 0.62,
          );
    final moveTime = reduce ? Duration.zero : const Duration(milliseconds: 750);

    return Stack(
      fit: StackFit.expand,
      children: [
        // 1. Lớp tối có ô sáng, trượt mượt từ nút này sang nút khác.
        IgnorePointer(
          child: TweenAnimationBuilder<Rect?>(
            tween: RectTween(end: hole),
            duration: reduce
                ? Duration.zero
                : const Duration(milliseconds: 500),
            curve: Curves.easeInOutCubic,
            builder: (context, r, _) => CustomPaint(
              painter: _DimPainter(r ?? hole, _dim, _pad),
              size: Size.infinite,
            ),
          ),
        ),

        // 2. Chặn chạm vào app phía dưới. Bước "thêm người thân" chừa ô sáng cho bấm xuyên qua.
        ..._barriers(target, c.step.interactive, size),

        // 3. Con trỏ.
        AnimatedPositioned(
          duration: moveTime,
          curve: Curves.easeInOutCubic,
          left: cursorAt.dx - 4,
          top: cursorAt.dy - 3,
          child: const IgnorePointer(
            child: CustomPaint(size: Size(28, 28), painter: _CursorPainter()),
          ),
        ),
        if (c.ready && !reduce)
          Positioned(
            left: cursorAt.dx - 22,
            top: cursorAt.dy - 22,
            child: IgnorePointer(
              child: _Ripple(key: ValueKey('r${c.step.id}')),
            ),
          ),

        // 4. Bong bóng giải thích, chỉ hiện khi con trỏ đã tới nơi.
        Positioned.fill(
          child: CustomSingleChildLayout(
            delegate: _TipLayout(target?.inflate(_pad), media.padding),
            child: AnimatedOpacity(
              opacity: c.ready ? 1 : 0,
              duration: reduce
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              child: IgnorePointer(
                ignoring: !c.ready,
                child: _Tip(controller: c, isDark: isDark),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Một tấm chắn phủ cả màn hình; hoặc bốn tấm quanh ô sáng để chạm xuyên qua được ô đó.
  List<Widget> _barriers(Rect? target, bool passThrough, Size size) {
    Widget block() =>
        GestureDetector(behavior: HitTestBehavior.opaque, onTap: () {});
    if (target == null || !passThrough) {
      return [Positioned.fill(child: block())];
    }
    final h = target.inflate(_pad);
    return [
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: math.max(0, h.top),
        child: block(),
      ),
      Positioned(left: 0, right: 0, top: h.bottom, bottom: 0, child: block()),
      Positioned(
        left: 0,
        width: math.max(0, h.left),
        top: h.top,
        height: h.height,
        child: block(),
      ),
      Positioned(
        left: h.right,
        right: 0,
        top: h.top,
        height: h.height,
        child: block(),
      ),
    ];
  }
}

class _Tip extends StatelessWidget {
  const _Tip({required this.controller, required this.isDark});
  final TourController controller;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final s = c.step;
    final ink = isDark ? AppColors.white : AppColors.softInk;
    final muted = isDark ? AppColors.ink300 : AppColors.softInkMuted;
    final accent = isDark ? AppColors.primary : AppColors.royal;
    final t = Localization.translate;

    final primary = s.interactive
        ? TextButton(
            onPressed: c.next,
            style: TextButton.styleFrom(
              foregroundColor: accent,
              minimumSize: const Size(0, 44),
            ),
            child: Text(t(s.nextKey)),
          )
        : FilledButton(
            onPressed: c.next,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.royal,
              foregroundColor: AppColors.white,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 22),
              shape: const StadiumBorder(),
            ),
            child: Text(t(s.nextKey)),
          );

    return Semantics(
      liveRegion: true,
      child: Material(
        color: isDark ? AppColors.ink800 : AppColors.white,
        elevation: 10,
        shadowColor: AppColors.shadow,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.progress, style: TextStyle(fontSize: 12, color: muted)),
              const SizedBox(height: 2),
              Text(
                t(s.titleKey),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                  color: ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                t(s.bodyKey),
                style: TextStyle(fontSize: 13.5, height: 1.45, color: muted),
              ),
              const SizedBox(height: 8),
              // Wrap thay cho Row: chữ dài (tiếng Anh, cỡ chữ lớn) thì nút tự xuống dòng thay vì tràn.
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  children: [
                    if (!c.isFirst)
                      TextButton(
                        onPressed: c.back,
                        style: TextButton.styleFrom(
                          foregroundColor: muted,
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        child: Text(t('tourBack')),
                      ),
                    if (!c.isLast)
                      TextButton(
                        onPressed: c.finish,
                        style: TextButton.styleFrom(
                          foregroundColor: muted,
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        child: Text(t('tourSkip')),
                      ),
                    primary,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Đặt bong bóng dưới nút nếu nút nằm nửa trên màn hình, trên nút nếu nằm nửa dưới.
class _TipLayout extends SingleChildLayoutDelegate {
  _TipLayout(this.hole, this.safe);
  final Rect? hole;
  final EdgeInsets safe;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) => BoxConstraints(
    maxWidth: math.min(320, c.maxWidth - 32),
    maxHeight: c.maxHeight,
  );

  @override
  Offset getPositionForChild(Size size, Size child) {
    final h = hole;
    if (h == null) {
      return Offset(
        (size.width - child.width) / 2,
        (size.height - child.height) / 2,
      );
    }
    final x = (h.center.dx - child.width / 2).clamp(
      16.0,
      size.width - child.width - 16,
    );
    final below = h.center.dy < size.height / 2;
    final y = (below ? h.bottom + 18 : h.top - child.height - 18).clamp(
      safe.top + 12,
      size.height - child.height - safe.bottom - 12,
    );
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_TipLayout old) => old.hole != hole || old.safe != safe;
}

class _DimPainter extends CustomPainter {
  _DimPainter(this.hole, this.color, this.pad);
  final Rect hole;
  final Color color;
  final double pad;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    final has = hole.width > 1 && hole.height > 1;
    if (!has) {
      canvas.drawPath(full, Paint()..color = color);
      return;
    }
    final r = RRect.fromRectAndRadius(
      hole.inflate(pad),
      const Radius.circular(16),
    );
    final dim = Path.combine(
      PathOperation.difference,
      full,
      Path()..addRRect(r),
    );
    canvas.drawPath(dim, Paint()..color = color);
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.white,
    );
  }

  @override
  bool shouldRepaint(_DimPainter old) => old.hole != hole || old.color != color;
}

/// Con trỏ chuột kiểu mũi tên: nền trắng, viền xanh đậm; đầu mũi tên nằm ở (4, 3).
class _CursorPainter extends CustomPainter {
  const _CursorPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(4, 3)
      ..lineTo(4, 22)
      ..lineTo(9.2, 17.4)
      ..lineTo(12.8, 25.4)
      ..lineTo(16.2, 23.9)
      ..lineTo(12.6, 16.1)
      ..lineTo(19.8, 15.8)
      ..close();
    canvas.drawShadow(p, AppColors.ink900, 3, true);
    canvas.drawPath(p, Paint()..color = AppColors.white);
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round
        ..color = AppColors.softInk,
    );
  }

  @override
  bool shouldRepaint(_CursorPainter old) => false;
}

/// Vòng tròn loe ra một lần khi con trỏ tới nơi, giống cú bấm chuột.
class _Ripple extends StatefulWidget {
  const _Ripple({super.key});

  @override
  State<_Ripple> createState() => _RippleState();
}

class _RippleState extends State<_Ripple> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeOut.transform(_c.value);
        return Opacity(
          opacity: 1 - t,
          child: Transform.scale(
            scale: 0.3 + 1.2 * t,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.white, width: 3),
              ),
            ),
          ),
        );
      },
    );
  }
}
