import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_icons.dart';
import '../../core/state/app_state.dart';
import '../../core/l10n/localization.dart';
import '../../ui/common/app_icon.dart';
import '../../ui/common/motion.dart';
import '../../ui/cards/soft_card.dart';
import '../../ui/layout/soft_scaffold.dart';
import 'utils/device_format.dart';

/// Lịch sử hoạt động của thiết bị: lần nhận dữ liệu gần nhất và các cảnh báo, mới nhất ở trên.
class DeviceHistoryScreen extends StatelessWidget {
  final int elderlyId;
  const DeviceHistoryScreen({super.key, required this.elderlyId});

  @override
  Widget build(BuildContext context) {
    final state = AppState();
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final e = state.relatives.where((r) => r.id == elderlyId).firstOrNull;
        if (e == null) return const SoftScaffold(title: '', children: []);
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final ink = isDark ? AppColors.white : AppColors.ink900;
        final muted = isDark ? AppColors.ink300 : AppColors.ink700;

        // Dòng "nhận dữ liệu gần nhất" cộng với các cảnh báo của người này, mới nhất lên đầu.
        final events =
            <({DateTime time, String text, bool danger, FaIconData icon})>[
              (
                time: e.lastUpdated,
                text: Localization.translate('dvLastDataEvent'),
                danger: false,
                icon: AppIcons.wearable,
              ),
              for (final a in state.alerts.where((a) => a.elderlyId == e.id))
                (
                  time: a.time,
                  text: a.message,
                  danger: a.urgency == 'critical',
                  icon: a.urgency == 'critical'
                      ? AppIcons.error
                      : AppIcons.warning,
                ),
            ]..sort((a, b) => b.time.compareTo(a.time));

        return SoftScaffold(
          title: Localization.translate('dvHistoryTitle'),
          subtitle: e.wearableDevice,
          children: [
            if (events.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 40),
                child: Center(
                  child: Text(
                    Localization.translate('dvNoHistory'),
                    style: TextStyle(color: muted),
                  ),
                ),
              )
            else
              for (var i = 0; i < events.length; i++)
                FadeSlideIn(
                  delay: Duration(milliseconds: 45 * (i > 8 ? 8 : i)),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SoftCard(
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: events[i].danger
                                  ? (isDark
                                        ? AppColors.dangerNight
                                        : AppColors.dangerSoft.withValues(
                                            alpha: 0.6,
                                          ))
                                  : (isDark
                                        ? AppColors.ink700
                                        : AppColors.royalSoft),
                            ),
                            child: Center(
                              child: AppIcon(
                                events[i].icon,
                                size: 17,
                                color: events[i].danger
                                    ? AppColors.dangerText(isDark)
                                    : (isDark
                                          ? AppColors.primary
                                          : AppColors.royal),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              events[i].text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            deviceStamp(events[i].time),
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}
