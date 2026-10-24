import 'package:flutter/material.dart';
import '../utils/app_colors.dart';
import '../utils/app_icons.dart';
import 'app_icon.dart';

/// Nút bấm kích thước lớn tối ưu cho thao tác khẩn cấp
class BigButton extends StatelessWidget {
  final String label;
  final FaIconData icon;
  final Color color;
  final VoidCallback onPressed;
  final double height;
  final double iconSize;
  final double fontSize;

  const BigButton({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
    this.height = 70.0,
    this.iconSize = 28.0,
    this.fontSize = 16.0,
  });

  @override
  Widget build(BuildContext context) {
    // Chữ/icon trắng trên nền đậm (đỏ SOS...), chữ tối trên nền sáng (cyan, vàng...) để luôn đọc được.
    final foreground = ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : AppColors.onPrimary;
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(16),
          splashColor: foreground.withValues(alpha: 0.2),
          highlightColor: foreground.withValues(alpha: 0.1),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppIcon(
                  icon,
                  color: foreground,
                  size: iconSize,
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: foreground,
                      fontSize: fontSize,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
