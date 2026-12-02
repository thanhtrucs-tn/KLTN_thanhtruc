import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_icons.dart';
import '../../core/l10n/localization.dart';
import '../../ui/common/app_icon.dart';
import '../../ui/common/motion.dart';
import '../../ui/cards/soft_card.dart';
import '../../ui/layout/soft_scaffold.dart';
import 'utils/device_format.dart';

/// Cập nhật firmware. ĐANG MÔ PHỎNG: backend chưa có API firmware, số phiên bản là giả.
class DeviceFirmwareScreen extends StatefulWidget {
  const DeviceFirmwareScreen({super.key});

  @override
  State<DeviceFirmwareScreen> createState() => _DeviceFirmwareScreenState();
}

class _DeviceFirmwareScreenState extends State<DeviceFirmwareScreen> {
  bool _checking = false;
  bool _checked = false;

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _checked = false;
    });
    // Mô phỏng: backend chưa có API firmware nên chỉ giả lập thời gian kiểm tra.
    await Future.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;
    setState(() {
      _checking = false;
      _checked = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.white : AppColors.ink900;
    final muted = isDark ? AppColors.ink300 : AppColors.ink700;
    final accent = isDark ? AppColors.primary : AppColors.royal;
    return SoftScaffold(
      title: Localization.translate('dvFwTitle'),
      children: [
        FadeSlideIn(
          child: SoftCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.ink700 : AppColors.royalSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: AppIcon(AppIcons.update, size: 26, color: accent),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  Localization.translate('dvFwCurrent'),
                  style: TextStyle(fontSize: 13, color: muted),
                ),
                Text(
                  kFirmwareVersion,
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 6),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Text(
                    _checked ? Localization.translate('dvFwLatest') : '',
                    key: ValueKey(_checked),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.ok : AppColors.okDeep,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _checking ? null : _check,
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: isDark
                          ? AppColors.onPrimary
                          : AppColors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: const StadiumBorder(),
                    ),
                    child: _checking
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(Localization.translate('dvFwChecking')),
                            ],
                          )
                        : Text(
                            Localization.translate('dvFwCheck'),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                  ),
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
  }
}
