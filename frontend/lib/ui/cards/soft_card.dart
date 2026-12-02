import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

/// Thẻ trắng bo mềm, đổ bóng nhẹ, dùng chung cho các khối trong giao diện "mềm".
/// Truyền [onTap] để thẻ bấm được: có hiệu ứng chạm, và khi rê chuột (web/máy tính)
/// thẻ nổi lên nhẹ, bóng đậm hơn. Tôn trọng cài đặt "giảm chuyển động".
class SoftCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;
  final Color? color;
  final double radius;

  /// Viền quanh thẻ (mặc định không viền), dùng để làm nổi một thẻ.
  final Color? borderColor;

  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin = EdgeInsets.zero,
    this.onTap,
    this.color,
    this.radius = 18,
    this.borderColor,
  });

  @override
  State<SoftCard> createState() => _SoftCardState();
}

class _SoftCardState extends State<SoftCard> {
  bool _hover = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduce = MediaQuery.of(context).disableAnimations;
    final tappable = widget.onTap != null;
    final bg = widget.color ?? (isDark ? AppColors.ink800 : AppColors.white);
    final shape = BorderRadius.circular(widget.radius);
    final lifted = tappable && _hover && !_pressed;
    final scale = reduce || !tappable
        ? 1.0
        : (_pressed ? 0.97 : (_hover ? 1.02 : 1.0));
    final dur = reduce ? Duration.zero : const Duration(milliseconds: 160);

    return Padding(
      padding: widget.margin,
      child: MouseRegion(
        cursor: tappable ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: AnimatedScale(
          scale: scale,
          duration: dur,
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: dur,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: shape,
              border: widget.borderColor == null
                  ? null
                  : Border.all(color: widget.borderColor!, width: 1.5),
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: AppColors.softShadow,
                        blurRadius: lifted ? 26 : 16,
                        offset: Offset(0, lifted ? 10 : 4),
                      ),
                    ],
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: shape,
                onTap: widget.onTap,
                onHighlightChanged: (v) => setState(() => _pressed = v),
                child: Padding(padding: widget.padding, child: widget.child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
