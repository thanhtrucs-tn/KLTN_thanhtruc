import 'package:flutter/material.dart';
import '../../core/models/elderly_model.dart';
import '../../services/api/api_client.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_icons.dart';
import '../../core/state/app_state.dart';
import '../../core/l10n/localization.dart';
import '../../ui/common/app_icon.dart';
import '../../ui/common/motion.dart';
import '../../ui/cards/soft_card.dart';
import '../../ui/layout/soft_scaffold.dart';
import 'widgets/device_art.dart';
import 'device_detail_screen.dart';
import 'device_settings_screen.dart';
import 'device_history_screen.dart';
import 'device_firmware_screen.dart';

/// Luồng QUẢN LÝ THIẾT BỊ của một người thân:
///
/// ```
/// Quản lý thiết bị ─┬─ Xem chi tiết ........ DeviceDetailScreen
///                   ├─ Cài đặt thiết bị ..... DeviceSettingsScreen ─┬─ đổi mã thiết bị
///                   │                                               ├─ Đổ chuông (RingingDeviceScreen)
///                   │                                               └─ Nghe xung quanh (AmbientListenScreen)
///                   ├─ Lịch sử hoạt động .... DeviceHistoryScreen
///                   ├─ Cập nhật firmware .... DeviceFirmwareScreen
///                   └─ Xóa thiết bị ......... hộp xác nhận, rồi gỡ mã thiết bị khỏi người thân
/// ```
class DeviceManagementScreen extends StatelessWidget {
  final int elderlyId;
  const DeviceManagementScreen({super.key, required this.elderlyId});

  @override
  Widget build(BuildContext context) {
    final state = AppState();
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final e = state.relatives.where((r) => r.id == elderlyId).firstOrNull;
        if (e == null) return const SoftScaffold(title: '', children: []);
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final has = e.wearableDevice.trim().isNotEmpty;
        return SoftScaffold(
          title: Localization.translate('dvTitle'),
          subtitle: Localization.translate('dvOf').replaceAll('{name}', e.name),
          children: [
            FadeSlideIn(child: _deviceCard(context, e, has, isDark)),
            const SizedBox(height: 14),
            FadeSlideIn(
              delay: const Duration(milliseconds: 80),
              child: SoftCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _row(
                      context,
                      AppIcons.settings,
                      Localization.translate('dvSettings'),
                      isDark,
                      () => _go(context, DeviceSettingsScreen(elderlyId: e.id)),
                    ),
                    if (has) ...[
                      _line(isDark),
                      _row(
                        context,
                        AppIcons.alerts,
                        Localization.translate('dvHistory'),
                        isDark,
                        () =>
                            _go(context, DeviceHistoryScreen(elderlyId: e.id)),
                      ),
                      _line(isDark),
                      _row(
                        context,
                        AppIcons.update,
                        Localization.translate('dvFirmware'),
                        isDark,
                        () => _go(context, const DeviceFirmwareScreen()),
                      ),
                      _line(isDark),
                      _row(
                        context,
                        AppIcons.delete,
                        Localization.translate('dvRemove'),
                        isDark,
                        () => _confirmRemove(context, e),
                        danger: true,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  static void _go(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  Widget _line(bool isDark) => Divider(
    height: 1,
    indent: 62,
    color: isDark ? AppColors.ink700 : AppColors.softLine,
  );

  Widget _row(
    BuildContext context,
    FaIconData icon,
    String label,
    bool isDark,
    VoidCallback onTap, {
    bool danger = false,
  }) {
    final color = danger
        ? AppColors.dangerText(isDark)
        : (isDark ? AppColors.primary : AppColors.royal);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: danger
                    ? (isDark
                          ? AppColors.dangerNight
                          : AppColors.dangerSoft.withValues(alpha: 0.6))
                    : (isDark ? AppColors.ink700 : AppColors.royalSoft),
                shape: BoxShape.circle,
              ),
              child: Center(child: AppIcon(icon, size: 16, color: color)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: danger
                      ? AppColors.dangerText(isDark)
                      : (isDark ? AppColors.white : AppColors.ink900),
                ),
              ),
            ),
            AppIcon(
              AppIcons.chevronRight,
              size: 13,
              color: isDark ? AppColors.ink400 : AppColors.ink500,
            ),
          ],
        ),
      ),
    );
  }

  Widget _deviceCard(
    BuildContext context,
    ElderlyModel e,
    bool has,
    bool isDark,
  ) {
    final ink = isDark ? AppColors.white : AppColors.ink900;
    final muted = isDark ? AppColors.ink300 : AppColors.ink700;
    final ok = isDark ? AppColors.ok : AppColors.okDeep;
    final statusColor = e.isOffline ? muted : ok;
    return SoftCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              const DeviceArt(),
              const SizedBox(width: 16),
              Expanded(
                child: has
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Localization.translate('dvDeviceName'),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            e.wearableDevice,
                            style: TextStyle(fontSize: 12.5, color: muted),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: statusColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                e.isOffline
                                    ? Localization.translate('statusOffline')
                                    : Localization.translate('dvConnected'),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: statusColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.ink700
                                  : AppColors.softBgTop.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AppIcon(
                                  AppIcons.battery,
                                  size: 14,
                                  color: e.battery <= 20
                                      ? AppColors.dangerText(isDark)
                                      : ok,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${e.battery}%',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Localization.translate('dvNoDevice'),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            Localization.translate('dvNoDeviceHint'),
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.35,
                              color: muted,
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: () => _go(
                context,
                has
                    ? DeviceDetailScreen(elderlyId: e.id)
                    : DeviceSettingsScreen(elderlyId: e.id),
              ),
              style: TextButton.styleFrom(
                backgroundColor: isDark
                    ? AppColors.ink700
                    : AppColors.royalSoft,
                foregroundColor: isDark ? AppColors.primary : AppColors.royal,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: const StadiumBorder(),
              ),
              child: Text(
                has
                    ? Localization.translate('dvDetail')
                    : Localization.translate('dvAttach'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmRemove(BuildContext context, ElderlyModel e) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(Localization.translate('dvRemoveTitle')),
        content: Text(
          Localization.translate('dvRemoveBody').replaceAll('{name}', e.name),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(Localization.translate('dvCancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.dangerDeep),
            child: Text(Localization.translate('dvRemoveConfirm')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await AppState().updateElderly(e.copyWith(wearableDevice: ''));
      messenger.showSnackBar(
        SnackBar(content: Text(Localization.translate('dvRemoved'))),
      );
    } catch (err) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            err is ApiException
                ? err.message
                : Localization.translate('dvRemoveFailed'),
          ),
        ),
      );
    }
  }
}
