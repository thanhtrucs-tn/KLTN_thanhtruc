import 'package:flutter/material.dart';
import '../core/l10n/localization.dart';
import '../theme/app_icons.dart';
import '../theme/app_colors.dart';
import '../ui/common/app_icon.dart';
import '../features/onboarding/tour_keys.dart';

/// Thanh điều hướng dưới cho 5 tab chính của SOS Care:
/// Trang chủ, Bản đồ, Sức khỏe, Lịch sử (cảnh báo), Cài đặt.
///
/// Kiểu "mềm": nền trắng bo góc trên, tab đang chọn có màu xanh đậm và gạch chân ngắn.
class SosBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final int alertBadgeCount;

  const SosBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.alertBadgeCount,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final items = <_NavItem>[
      _NavItem(AppIcons.home, Localization.translate('home')),
      _NavItem(AppIcons.mapTab, Localization.translate('tabMap')),
      _NavItem(AppIcons.healthTab, Localization.translate('tabHealth')),
      _NavItem(
        AppIcons.alerts,
        Localization.translate('alerts'),
        badge: alertBadgeCount,
      ),
      _NavItem(AppIcons.settings, Localization.translate('settings')),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark ? AppColors.ink900 : AppColors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: isDark
            ? null
            : const [
                BoxShadow(
                  color: AppColors.softShadow,
                  blurRadius: 16,
                  offset: Offset(0, -4),
                ),
              ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _NavButton(
                    // Điểm chỉ của hướng dẫn người dùng mới (chỉ có ở các tab được hướng dẫn).
                    key: TourKeys.tabs[i],
                    item: items[i],
                    selected: i == currentIndex,
                    isDark: isDark,
                    onTap: () => onTap(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final FaIconData icon;
  final String label;
  final int badge;
  const _NavItem(this.icon, this.label, {this.badge = 0});
}

class _NavButton extends StatelessWidget {
  final _NavItem item;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _NavButton({
    super.key,
    required this.item,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? (isDark ? AppColors.primary : AppColors.royal)
        : (isDark ? AppColors.ink400 : AppColors.softInkMuted);
    Widget icon = AppIcon(item.icon, size: 22, color: color);
    if (item.badge > 0) {
      icon = Badge(
        label: Text(item.badge > 99 ? '99+' : '${item.badge}'),
        child: icon,
      );
    }
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                icon,
                const SizedBox(height: 4),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: color,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
            if (selected)
              Positioned(
                bottom: 5,
                child: Container(
                  width: 26,
                  height: 3,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
