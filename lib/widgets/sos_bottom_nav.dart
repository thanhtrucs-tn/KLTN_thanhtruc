import 'package:flutter/material.dart';
import '../utils/localization.dart';
import '../utils/app_icons.dart';
import '../utils/app_colors.dart';
import 'app_icon.dart';

/// BottomNavigationBar dùng chung cho 5 tab chính của SOS Care.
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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return BottomNavigationBar(
      currentIndex: currentIndex,
      onTap: onTap,
      type: BottomNavigationBarType.fixed,
      backgroundColor: isDark ? AppColors.ink900 : Colors.white,
      selectedItemColor: AppColors.primaryText(isDark),
      unselectedItemColor: isDark ? AppColors.ink400 : AppColors.ink500,
      selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
      unselectedLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
      iconSize: 24,
      elevation: 8,
      items: [
        BottomNavigationBarItem(
          icon: const AppIcon(AppIcons.home),
          label: Localization.translate('home'),
        ),
        BottomNavigationBarItem(
          icon: alertBadgeCount > 0
              ? Badge(
                  label: Text(alertBadgeCount > 99 ? '99+' : '$alertBadgeCount'),
                  child: const AppIcon(AppIcons.alerts),
                )
              : const AppIcon(AppIcons.alerts),
          label: Localization.translate('alerts'),
        ),
        BottomNavigationBarItem(
          icon: const AppIcon(AppIcons.settings),
          label: Localization.translate('settings'),
        ),
      ],
    );
  }
}
