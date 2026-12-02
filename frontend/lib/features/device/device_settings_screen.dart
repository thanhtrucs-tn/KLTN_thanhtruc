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
import 'ambient_listen_screen.dart';
import 'qr_scan_screen.dart';
import 'ringing_device_screen.dart';

/// Cài đặt thiết bị: đổi mã (gõ tay hoặc quét QR), đổ chuông, nghe môi trường xung quanh.
class DeviceSettingsScreen extends StatelessWidget {
  final int elderlyId;
  const DeviceSettingsScreen({super.key, required this.elderlyId});

  Future<void> _editCode(BuildContext context, ElderlyModel e) async {
    final messenger = ScaffoldMessenger.of(context);
    final ctrl = TextEditingController(text: e.wearableDevice);
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(Localization.translate('dvCodeLabel')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: ctrl,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(hintText: 'ELDERLY-001'),
            ),
            const SizedBox(height: 10),
            Text(
              Localization.translate('dvCodeHint'),
              style: const TextStyle(fontSize: 12.5),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(Localization.translate('dvCancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: Text(Localization.translate('dvSave')),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (code == null) return;
    await _saveCode(messenger, e, code);
  }

  Future<void> _scanCode(BuildContext context, ElderlyModel e) async {
    final messenger = ScaffoldMessenger.of(context);
    final code = await QrScanScreen.scan(context);
    if (code != null) await _saveCode(messenger, e, code);
  }

  Future<void> _saveCode(
    ScaffoldMessengerState messenger,
    ElderlyModel e,
    String code,
  ) async {
    if (code.isEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text(Localization.translate('dvCodeEmpty'))),
      );
      return;
    }
    try {
      await AppState().updateElderly(e.copyWith(wearableDevice: code));
      messenger.showSnackBar(
        SnackBar(content: Text(Localization.translate('dvSaved'))),
      );
    } catch (err) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            err is ApiException
                ? err.message
                : Localization.translate('dvSaveFailed'),
          ),
        ),
      );
    }
  }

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
        final accent = isDark ? AppColors.primary : AppColors.royal;
        final has = e.wearableDevice.trim().isNotEmpty;
        final canRemote = has && !e.isOffline;

        Widget action(
          FaIconData icon,
          String title,
          String hint,
          VoidCallback onTap,
        ) => Opacity(
          opacity: canRemote ? 1 : 0.5,
          child: InkWell(
            onTap: canRemote ? onTap : null,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.ink700 : AppColors.royalSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: AppIcon(icon, size: 17, color: accent),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: ink,
                          ),
                        ),
                        Text(
                          hint,
                          style: TextStyle(fontSize: 12.5, color: muted),
                        ),
                      ],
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
          ),
        );

        return SoftScaffold(
          title: Localization.translate('dvSettingsTitle'),
          subtitle: e.name,
          children: [
            FadeSlideIn(
              child: SoftCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      Localization.translate('dvCodeLabel'),
                      style: TextStyle(fontSize: 13, color: muted),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            has
                                ? e.wearableDevice
                                : Localization.translate('dvNoDevice'),
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: ink,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => _editCode(context, e),
                          style: TextButton.styleFrom(
                            backgroundColor: isDark
                                ? AppColors.ink700
                                : AppColors.royalSoft,
                            foregroundColor: accent,
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
                            has
                                ? Localization.translate('dvChangeCode')
                                : Localization.translate('dvAttach'),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      Localization.translate('dvCodeHint'),
                      style: TextStyle(fontSize: 12, height: 1.4, color: muted),
                    ),
                    if (QrScanScreen.isSupported) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => _scanCode(context, e),
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: isDark
                                ? AppColors.onPrimary
                                : AppColors.white,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: const StadiumBorder(),
                          ),
                          icon: AppIcon(
                            AppIcons.qr,
                            size: 18,
                            color: isDark
                                ? AppColors.onPrimary
                                : AppColors.white,
                          ),
                          label: Text(
                            Localization.translate('qrScanButton'),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 8),
              child: Text(
                Localization.translate('dvRemote'),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: ink,
                ),
              ),
            ),
            FadeSlideIn(
              delay: const Duration(milliseconds: 80),
              child: SoftCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    action(
                      AppIcons.notifications,
                      Localization.translate('dvRing'),
                      Localization.translate('dvRingHint'),
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => RingingDeviceScreen(elderly: e),
                        ),
                      ),
                    ),
                    Divider(
                      height: 1,
                      indent: 68,
                      color: isDark ? AppColors.ink700 : AppColors.softLine,
                    ),
                    action(
                      AppIcons.listen,
                      Localization.translate('dvListen'),
                      Localization.translate('dvListenHint'),
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AmbientListenScreen(elderly: e),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (has && e.isOffline)
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 10, 6, 0),
                child: Text(
                  Localization.translate('dvNeedOnline'),
                  style: TextStyle(fontSize: 12.5, color: muted),
                ),
              ),
          ],
        );
      },
    );
  }
}
