import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../core/state/app_state.dart';
import '../../core/l10n/localization.dart';
import '../../ui/common/motion.dart';
import '../../ui/cards/soft_card.dart';
import '../../ui/layout/soft_scaffold.dart';
import 'utils/device_format.dart';

/// Chi tiết một thiết bị: trạng thái kết nối, pin và lối vào cài đặt, lịch sử, firmware.
class DeviceDetailScreen extends StatelessWidget {
  final int elderlyId;
  const DeviceDetailScreen({super.key, required this.elderlyId});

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
        final ok = isDark ? AppColors.ok : AppColors.okDeep;

        Widget field(String label, String value, {Color? valueColor}) =>
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 128,
                    child: Text(
                      label,
                      style: TextStyle(fontSize: 13.5, color: muted),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      value,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: valueColor ?? ink,
                      ),
                    ),
                  ),
                ],
              ),
            );

        return SoftScaffold(
          title: Localization.translate('dvDetailTitle'),
          subtitle: e.wearableDevice,
          children: [
            FadeSlideIn(
              child: SoftCard(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(
                  children: [
                    field(Localization.translate('dvWearer'), e.name),
                    field(Localization.translate('dvCode'), e.wearableDevice),
                    field(
                      Localization.translate('dvType'),
                      Localization.translate('dvDeviceName'),
                    ),
                    field(
                      Localization.translate('dvStatus'),
                      e.isOffline
                          ? Localization.translate('statusOffline')
                          : Localization.translate('dvConnected'),
                      valueColor: e.isOffline ? muted : ok,
                    ),
                    field(
                      Localization.translate('dvBattery'),
                      '${e.battery}%',
                      valueColor: e.battery <= 20
                          ? AppColors.dangerText(isDark)
                          : null,
                    ),
                    field(
                      Localization.translate('dvLastData'),
                      deviceStamp(e.lastUpdated),
                    ),
                    field(
                      Localization.translate('dvGps'),
                      e.hasLocation
                          ? '${e.latitude.toStringAsFixed(5)}, ${e.longitude.toStringAsFixed(5)}'
                          : Localization.translate('dvNoGps'),
                    ),
                    field(
                      Localization.translate('dvFwVersion'),
                      kFirmwareVersion,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                Localization.translate('dvSimNote'),
                style: TextStyle(fontSize: 11.5, color: muted),
              ),
            ),
          ],
        );
      },
    );
  }
}
