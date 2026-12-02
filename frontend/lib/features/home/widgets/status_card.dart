import 'package:flutter/material.dart';
import '../../../core/models/elderly_model.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_icons.dart';
import '../../../core/state/app_state.dart';
import '../../../core/l10n/localization.dart';
import '../../../ui/common/motion.dart';
import '../../../ui/common/app_icon.dart';
import '../../relatives/elderly_detail_screen.dart';
import '../utils/home_format.dart';

/// Khối "Trạng thái hiện tại": an toàn, cảnh báo, khẩn cấp hoặc mất kết nối.
class StatusCard extends StatelessWidget {
  const StatusCard({
    super.key,
    required this.e,
    required this.ink,
    required this.muted,
    required this.isDark,
  });
  final ElderlyModel e;
  final Color ink;
  final Color muted;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = _status(e, isDark);
    final safe =
        !e.isOffline && e.status != 'critical' && e.status != 'warning';
    // Nền khối đổi theo trạng thái để nhìn là biết ngay: đỏ nhạt (khẩn cấp), vàng nhạt (cảnh báo),
    // xám (mất kết nối), xanh nhạt (an toàn).
    final Color soft;
    if (isDark) {
      soft = e.status == 'critical' && !e.isOffline
          ? AppColors.dangerNight
          : AppColors.ink800;
    } else if (e.isOffline) {
      soft = AppColors.ink100;
    } else if (e.status == 'critical') {
      soft = AppColors.dangerSoft.withValues(alpha: 0.6);
    } else if (e.status == 'warning') {
      soft = AppColors.amberSoft;
    } else {
      soft = AppColors.royalSoft.withValues(alpha: 0.75);
    }
    // Dòng giải thích: cảnh báo mới nhất của người này (khẩn cấp / cảnh báo), hoặc gợi ý khi mất kết nối.
    String? reason;
    if (e.isOffline) {
      reason = Localization.translate('homeOfflineHint');
    } else if (!safe) {
      final latest =
          AppState().alerts.where((a) => a.elderlyId == e.id).toList()
            ..sort((a, b) => b.time.compareTo(a.time));
      reason = latest.isEmpty ? null : latest.first.message;
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          // Khẩn cấp: vòng sóng nhanh + nhấp nháy; cảnh báo: chậm hơn; còn lại đứng yên.
          SizedBox(
            width: 54,
            height: 54,
            child: OverflowBox(
              maxWidth: 81,
              maxHeight: 81,
              child: PulseRing(
                size: 54,
                color: color,
                active:
                    !e.isOffline &&
                    (e.status == 'critical' || e.status == 'warning'),
                period: Duration(
                  milliseconds: e.status == 'critical' ? 1000 : 1800,
                ),
                child: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Center(child: AppIcon(icon, size: 28, color: color)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Localization.translate('homeStatusLabel'),
                  style: TextStyle(fontSize: 12, color: muted),
                ),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: safe ? ink : color,
                    height: 1.15,
                  ),
                ),
                if (reason != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2, bottom: 2),
                    child: Text(
                      reason,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: isDark ? ink : AppColors.ink700,
                      ),
                    ),
                  ),
                Text(
                  Localization.translate(
                    'homeUpdatedAt',
                  ).replaceAll('{t}', formatStamp(e.lastUpdated)),
                  style: TextStyle(fontSize: 11, color: muted),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ElderlyDetailScreen(elderlyId: e.id),
              ),
            ),
            style: TextButton.styleFrom(
              backgroundColor: isDark ? AppColors.ink700 : AppColors.white,
              foregroundColor: isDark ? AppColors.primary : AppColors.royal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: const StadiumBorder(),
            ),
            child: Text(
              '${Localization.translate('homeViewDetail')} →',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  /// Chữ, màu và icon ứng với trạng thái.
  (String, Color, FaIconData) _status(ElderlyModel e, bool isDark) {
    if (e.isOffline) {
      return (
        Localization.translate('statusOffline'),
        AppColors.ink500,
        AppIcons.offline,
      );
    }
    switch (e.status) {
      case 'critical':
        return (
          Localization.translate('statusCriticalText'),
          AppColors.dangerText(isDark),
          AppIcons.error,
        );
      case 'warning':
        return (
          Localization.translate('statusWarningText'),
          isDark ? AppColors.amber : AppColors.amberDeep,
          AppIcons.warning,
        );
      default:
        return (
          Localization.translate('homeStatusSafe'),
          (isDark ? AppColors.ok : AppColors.okDeep),
          AppIcons.appLogo,
        );
    }
  }
}
