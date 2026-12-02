import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_icons.dart';
import '../common/app_icon.dart';

/// Trạng thái trống / lỗi giữa màn hình: biểu tượng xám, tiêu đề, lời nhắn và nút (nếu có).
/// Dùng ở màn Lịch sử trò chuyện và Theo dõi sức khỏe.
class StateMessage extends StatelessWidget {
  /// Bỏ trống thì không hiện biểu tượng
  final FaIconData? icon;
  final String title;
  final String message;
  final Widget? action;

  const StateMessage({
    super.key,
    this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              AppIcon(
                icon!,
                size: 32,
                color: isDark ? AppColors.ink500 : AppColors.ink300,
              ),
              const SizedBox(height: 14),
            ],
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : AppColors.ink800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? AppColors.ink400 : AppColors.ink500,
                height: 1.4,
              ),
            ),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

/// Nút viền xám cho trạng thái lỗi / trống ("Thử lại", "Xóa lọc").
class StateMessageButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  const StateMessageButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: isDark ? Colors.white : AppColors.ink800,
        side: BorderSide(color: isDark ? AppColors.ink600 : AppColors.ink300),
        minimumSize: const Size(120, 44),
      ),
      child: Text(label),
    );
  }
}

/// Nút chữ gạch chân cho trạng thái lỗi / trống ("Thử lại", "Xoá lọc") khi không cần viền.
class StateMessageLink extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  const StateMessageLink({
    super.key,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isDark ? Colors.white : AppColors.ink900;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: color,
        minimumSize: const Size(64, 44),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          decoration: TextDecoration.underline,
          decorationColor: color,
        ),
      ),
    );
  }
}
