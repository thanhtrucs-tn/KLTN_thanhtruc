import 'package:flutter/material.dart';
import '../../../core/models/elderly_model.dart';
import '../../../core/l10n/localization.dart';
import '../../../ui/avatar/avatar_picker.dart';
import '../../../theme/app_colors.dart';

/// Ảnh đại diện của người thân, chạm để chọn ảnh khác.
class RelativeAvatarCard extends StatelessWidget {
  final ElderlyModel relative;
  final ValueChanged<String> onPicked;

  const RelativeAvatarCard({
    super.key,
    required this.relative,
    required this.onPicked,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.ink800 : Colors.white;

    return Card(
      elevation: 1,
      color: cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            AvatarPicker(
              avatarUrl: relative.avatar,
              avatarLocalPath: relative.avatarLocalPath,
              radius: 56,
              onPicked: onPicked,
            ),
            const SizedBox(height: 8),
            Text(
              Localization.translate('tapAvatarToPickFromGallery'),
              style: const TextStyle(fontSize: 13, color: AppColors.ink500),
            ),
          ],
        ),
      ),
    );
  }
}
