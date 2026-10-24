import 'package:flutter/material.dart';
import '../models/elderly_model.dart';
import '../utils/localization.dart';
import 'device_online_badge.dart';
import 'elderly_avatar.dart';
import 'vital_badge.dart';
import '../utils/app_icons.dart';
import '../utils/app_colors.dart';

/// Phần nội dung hiển thị bên trong card người cao tuổi.
class ElderlyCardContent extends StatelessWidget {
  final ElderlyModel elderly;
  final Color statusDotColor;
  final String statusText;

  const ElderlyCardContent({
    super.key,
    required this.elderly,
    required this.statusDotColor,
    required this.statusText,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Nhãn trạng thái: nền nhạt + chữ đậm cùng tông (chữ pastel trên nền trắng không đọc được).
    final Color pillBackground;
    final Color pillForeground;
    if (elderly.isOffline) {
      pillBackground = isDark ? AppColors.ink700 : AppColors.ink100;
      pillForeground = AppColors.mutedText(isDark);
    } else if (elderly.status == 'critical') {
      pillBackground = isDark ? AppColors.dangerDeep.withValues(alpha: 0.35) : AppColors.dangerSoft;
      pillForeground = AppColors.dangerText(isDark);
    } else if (elderly.status == 'warning') {
      pillBackground = isDark ? AppColors.warning.withValues(alpha: 0.18) : AppColors.warning;
      pillForeground = AppColors.warningText(isDark);
    } else {
      pillBackground = isDark ? AppColors.success.withValues(alpha: 0.2) : AppColors.successSoft;
      pillForeground = AppColors.successText(isDark);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ElderlyAvatar(elderly: elderly, radius: 28),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          elderly.name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                        ),
                      ),
                      const SizedBox(width: 8),
                      DeviceOnlineBadge(elderly: elderly),
                      const SizedBox(width: 8),
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(color: statusDotColor, shape: BoxShape.circle),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${Localization.translate('wearableDevice')}: ${elderly.wearableDevice}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: AppColors.ink500, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: VitalBadge(
                icon: AppIcons.health,
                color: AppColors.primaryText(isDark),
                value: elderly.isOffline ? '--' : '${elderly.heartRate} bpm',
                isSmall: false,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: VitalBadge(
                icon: AppIcons.oxygen,
                color: AppColors.secondaryText(isDark),
                value: elderly.isOffline ? '--' : 'SpO2: ${elderly.spo2}%',
                isSmall: false,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: VitalBadge(
                icon: AppIcons.battery,
                color: elderly.battery > 30 ? AppColors.successText(isDark) : AppColors.warningText(isDark),
                value: '${elderly.battery}%',
                isSmall: false,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                '${Localization.translate('lastUpdate')}: ${elderly.lastUpdated.hour}:${elderly.lastUpdated.minute.toString().padLeft(2, '0')}',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppColors.ink500, fontWeight: FontWeight.w500),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: pillBackground,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  statusText.toUpperCase(),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: pillForeground,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
