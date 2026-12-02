import 'package:flutter/material.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_colors.dart';
import '../common/app_icon.dart';
import '../common/sos_logo.dart';

/// AppBar dùng chung với nền sáng/tối cho SOS Care.
/// Tự động hiển thị nút quay lại khi có thể pop (Navigator.canPop == true).
class SosAppHeader extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String? subtitle;

  /// Bắt buộc hiển thị nút quay lại (override mọi logic tự động).
  final bool showBackButton;

  /// Ẩn nút quay lại ngay cả khi có thể pop.
  final bool hideBackButton;

  /// Custom widget thay cho nút quay lại mặc định.
  final Widget? leading;

  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;

  /// Hiển thị logo SOS Care trước tiêu đề (mặc định bật cho toàn bộ app).
  final bool showLogo;

  /// Header của 3 màn tab chính (Trang chủ, Cảnh báo, Cài đặt): logo 44px trên thanh cao 64.
  /// Các màn con (có nút quay lại) giữ logo 32px trên thanh 56 để tiêu đề dài không bị tràn.
  final bool prominentLogo;

  const SosAppHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.showBackButton = false,
    this.hideBackButton = false,
    this.leading,
    this.actions,
    this.bottom,
    this.showLogo = true,
    this.prominentLogo = false,
  });

  // preferredSize và AppBar.toolbarHeight phải dùng chung số này để khỏi bị overflow.
  double get _toolbarHeight => prominentLogo ? 64 : kToolbarHeight;

  @override
  Size get preferredSize {
    final bottomHeight = bottom?.preferredSize.height ?? 0.0;
    return Size.fromHeight(
      _toolbarHeight + bottomHeight + (subtitle != null ? 8 : 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foregroundColor = isDark ? Colors.white : AppColors.ink800;

    // Tự động hiển thị nút quay lại khi có thể pop.
    final canPop = Navigator.canPop(context);
    final shouldShowBack = !hideBackButton && (showBackButton || canPop);

    Widget? leadingWidget;
    if (leading != null) {
      leadingWidget = leading;
    } else if (shouldShowBack) {
      leadingWidget = IconButton(
        icon: AppIcon(AppIcons.backSoft, color: foregroundColor),
        onPressed: () => Navigator.of(context).pop(),
        tooltip: 'Quay lại',
      );
    }

    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: _toolbarHeight,
      leading: leadingWidget,
      title: Row(
        children: [
          if (showLogo) ...[
            if (prominentLogo)
              const SosLogo(size: 44, radius: 12, padding: 2)
            else
              const SosLogo(size: 32, radius: 9, padding: 1),
            SizedBox(width: prominentLogo ? 12 : 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    maxLines: 1,
                    style: TextStyle(
                      color: foregroundColor,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (subtitle != null)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      subtitle!,
                      maxLines: 1,
                      style: TextStyle(
                        color: isDark ? Colors.white70 : AppColors.ink500,
                        fontSize: 13,
                        fontWeight: FontWeight.normal,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      actions: actions,
      bottom: bottom,
      backgroundColor: isDark ? AppColors.ink900 : Colors.white,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      // Chỉ kẻ một đường mảnh ở đáy; màu theo chế độ sáng/tối (viền sáng bốn cạnh trên nền tối
      // nhìn như đóng khung trắng).
      shape: Border(
        bottom: BorderSide(
          color: isDark ? AppColors.ink800 : AppColors.ink200,
          width: 1.0,
        ),
      ),
    );
  }
}
