import 'package:flutter/material.dart';
import '../../../core/models/elderly_model.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_icons.dart';
import '../../../core/state/app_state.dart';
import '../../../core/l10n/localization.dart';
import '../../../ui/common/app_icon.dart';
import '../../../ui/cards/soft_card.dart';
import '../../alerts/alert_detail_screen.dart';
import '../utils/home_format.dart';

/// Hai cảnh báo mới nhất của người thân đang chọn.
class RecentAlerts extends StatelessWidget {
  const RecentAlerts({
    super.key,
    required this.state,
    required this.e,
    required this.ink,
    required this.muted,
    required this.isDark,
  });
  final AppState state;
  final ElderlyModel e;
  final Color ink;
  final Color muted;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final list = state.alerts.where((a) => a.elderlyId == e.id).toList()
      ..sort((a, b) => b.time.compareTo(a.time));
    if (list.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: Text(
          Localization.translate('homeNoAlerts'),
          style: TextStyle(fontSize: 13, color: muted),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final a in list.take(2))
          SoftCard(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => AlertDetailScreen(alert: a)),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: a.urgency == 'critical'
                        ? (isDark
                              ? AppColors.dangerNight
                              : AppColors.dangerSoft)
                        : AppColors.amberSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: AppIcon(
                      AppIcons.warning,
                      size: 20,
                      color: a.urgency == 'critical'
                          ? AppColors.dangerText(isDark)
                          : AppColors.amberDeep,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.urgency == 'critical'
                            ? Localization.translate('statusCriticalText')
                            : Localization.translate('statusWarningText'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: a.urgency == 'critical'
                              ? AppColors.dangerText(isDark)
                              : ink,
                        ),
                      ),
                      Text(
                        a.message,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    ],
                  ),
                ),
                Text(
                  formatStamp(a.time),
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 11, color: muted),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
