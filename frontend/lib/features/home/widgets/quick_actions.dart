import 'package:flutter/material.dart';
import '../../../core/models/elderly_model.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_icons.dart';
import '../../../core/state/app_state.dart';
import '../../../core/l10n/localization.dart';
import '../../../ui/common/app_icon.dart';
import '../../../ui/cards/soft_card.dart';
import '../../device/device_management_screen.dart';
import '../../alerts/remote_sos_screen.dart';
import '../../onboarding/tour_keys.dart';
import '../utils/home_format.dart';

/// Bốn nút nhanh: theo dõi trên bản đồ, báo SOS từ xa, trợ lý AI, thiết bị.
class QuickActions extends StatelessWidget {
  const QuickActions({
    super.key,
    required this.state,
    required this.e,
    required this.ink,
    required this.isDark,
  });
  final AppState state;
  final ElderlyModel e;
  final Color ink;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final accent = isDark ? AppColors.primary : AppColors.royal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _button(
              AppIcons.location,
              Localization.translate('qaTrack'),
              accent,
              ink,
              isDark,
              () => state.setNavIndex(HomeTabs.map),
            ),
            const SizedBox(width: 10),
            _button(
              AppIcons.sos,
              Localization.translate('qaSos'),
              AppColors.danger,
              ink,
              isDark,
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => RemoteSosScreen(elderly: e)),
              ),
              danger: true,
              tourKey: TourKeys.sos,
            ),
            const SizedBox(width: 10),
            _button(
              AppIcons.message,
              Localization.translate('qaChat'),
              accent,
              ink,
              isDark,
              () => Navigator.pushNamed(context, '/chat'),
            ),
            const SizedBox(width: 10),
            _button(
              AppIcons.settings,
              Localization.translate('qaDevice'),
              accent,
              ink,
              isDark,
              () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DeviceManagementScreen(elderlyId: e.id),
                ),
              ),
              tourKey: TourKeys.device,
            ),
          ],
        ),
      ),
    );
  }

  Widget _button(
    FaIconData icon,
    String label,
    Color color,
    Color ink,
    bool isDark,
    VoidCallback onTap, {
    bool danger = false,
    GlobalKey? tourKey,
  }) {
    return Expanded(
      child: SoftCard(
        key: tourKey,
        onTap: onTap,
        radius: 16,
        color: danger
            ? (isDark
                  ? AppColors.dangerNight
                  : AppColors.dangerSoft.withValues(alpha: 0.55))
            : null,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Column(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: danger
                    ? AppColors.white
                    : (isDark ? AppColors.ink700 : AppColors.royalSoft),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(child: AppIcon(icon, size: 19, color: color)),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.25,
                fontWeight: FontWeight.w600,
                color: danger
                    ? (isDark ? AppColors.dangerOnDark : AppColors.dangerDeep)
                    : ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
