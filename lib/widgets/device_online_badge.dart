import 'package:flutter/material.dart';
import '../models/elderly_model.dart';
import '../utils/localization.dart';
import '../utils/app_colors.dart';

/// Badge hiển thị trạng thái thiết bị đang ONLINE hay OFFLINE.
///
/// Được thiết kế để thay đổi ngay lập tức khi [ElderlyModel.isOffline]
/// thay đổi, giúp người dùng nhận biết realtime thiết bị người thân.
class DeviceOnlineBadge extends StatelessWidget {
  final ElderlyModel elderly;

  const DeviceOnlineBadge({super.key, required this.elderly});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isOnline = !elderly.isOffline;

    final backgroundColor = isOnline
        ? (isDark ? AppColors.onlineDeep.withValues(alpha: 0.35) : AppColors.onlineSoft)
        : (isDark ? AppColors.ink700 : AppColors.ink100);
    final textColor = isOnline
        ? AppColors.onlineText(isDark)
        : (isDark ? AppColors.ink400 : AppColors.ink500);
    final dotColor = isOnline ? AppColors.online : AppColors.ink400;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isOnline
              ? AppColors.online
              : (isDark ? AppColors.ink500 : AppColors.ink300),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
              boxShadow: isOnline
                  ? [
                      BoxShadow(
                        color: dotColor.withValues(alpha: 0.5),
                        blurRadius: 4,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            isOnline ? Localization.translate('online') : Localization.translate('offline'),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: textColor,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}
