import 'package:flutter/material.dart';
import '../../../core/l10n/localization.dart';
import '../../../theme/app_icons.dart';
import '../../../theme/app_colors.dart';
import '../../../ui/common/app_icon.dart';

/// Nút lưu ở cuối màn, hiện vòng quay khi đang gửi.
class SaveRelativeButton extends StatelessWidget {
  final bool saving;
  final VoidCallback onPressed;

  const SaveRelativeButton({
    super.key,
    required this.saving,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ElevatedButton.icon(
        onPressed: saving ? null : onPressed,
        style: ElevatedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: saving
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.onPrimary,
                ),
              )
            : const AppIcon(AppIcons.save),
        label: Text(
          saving ? 'Đang lưu...' : Localization.translate('save'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
