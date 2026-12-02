import 'package:flutter/material.dart';
import '../qr_scan_screen.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_icons.dart';
import '../../../core/l10n/localization.dart';
import '../../../ui/common/app_icon.dart';

/// Nút quét mã QR đặt cuối ô "Mã thiết bị": quét xong thì điền mã vào [controller].
/// Nền tảng không có camera quét (Windows) thì không hiện.
class QrScanButton extends StatelessWidget {
  final TextEditingController controller;
  const QrScanButton({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    if (!QrScanScreen.isSupported) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: Localization.translate('qrScanButton'),
      onPressed: () async {
        final code = await QrScanScreen.scan(context);
        if (code != null) controller.text = code;
      },
      icon: AppIcon(
        AppIcons.qr,
        size: 20,
        color: isDark ? AppColors.primary : AppColors.royal,
      ),
    );
  }
}
