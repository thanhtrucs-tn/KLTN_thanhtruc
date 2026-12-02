import 'package:flutter/material.dart';
import '../../../core/models/elderly_model.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_icons.dart';
import '../../../core/state/app_state.dart';
import '../../../core/l10n/localization.dart';
import '../../health/utils/step_simulator.dart';
import '../../../ui/common/app_icon.dart';
import '../../../ui/cards/soft_card.dart';
import '../utils/home_format.dart';

/// Ba ô số liệu của người thân đang chọn: kết nối, pin, bước chân hôm nay.
class StatRow extends StatelessWidget {
  const StatRow({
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
    final steps = StepSimulator.dayTotal(e.id, DateTime.now(), DateTime.now());
    final okColor = (isDark ? AppColors.ok : AppColors.okDeep);
    final connColor = e.isOffline ? muted : okColor;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _tile(
                icon: e.isOffline ? AppIcons.offline : AppIcons.checkCircle,
                iconColor: connColor,
                value: e.isOffline
                    ? Localization.translate('statusOffline')
                    : Localization.translate('homeConnected'),
                unit: '',
                caption: e.wearableDevice,
                captionColor: muted,
                dotColor: connColor,
                ink: ink,
                muted: muted,
                smallValue: true,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _tile(
                icon: AppIcons.battery,
                iconColor: e.battery <= 20
                    ? AppColors.dangerText(isDark)
                    : okColor,
                value: '${e.battery}%',
                unit: Localization.translate('homeBatteryUnit'),
                caption: e.battery <= 20
                    ? Localization.translate('statusWarningText')
                    : Localization.translate('statusSafeText'),
                captionColor: muted,
                dotColor: e.battery <= 20
                    ? AppColors.dangerText(isDark)
                    : okColor,
                ink: ink,
                muted: muted,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _tile(
                icon: AppIcons.wearable,
                iconColor: isDark ? AppColors.primary : AppColors.royal,
                value: formatNumber(steps),
                unit: Localization.translate('stUnit'),
                caption: Localization.translate('homeToday'),
                captionColor: muted,
                dotColor: okColor,
                ink: ink,
                muted: muted,
                onTap: () => AppState().setNavIndex(HomeTabs.health),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile({
    required FaIconData icon,
    required Color iconColor,
    required String value,
    required String unit,
    required String caption,
    required Color captionColor,
    required Color dotColor,
    required Color ink,
    required Color muted,
    VoidCallback? onTap,
    bool smallValue = false,
  }) {
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(icon, size: 20, color: iconColor),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: smallValue ? 14 : 20,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 3),
                Text(unit, style: TextStyle(fontSize: 11, color: muted)),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: captionColor),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
