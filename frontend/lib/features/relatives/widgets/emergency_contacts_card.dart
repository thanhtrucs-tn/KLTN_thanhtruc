import 'package:flutter/material.dart';
import '../../../core/models/emergency_contact_model.dart';
import '../../../core/l10n/localization.dart';
import '../../../theme/app_icons.dart';
import '../../../theme/app_colors.dart';
import '../../../ui/avatar/app_avatar.dart';
import '../../../ui/common/app_icon.dart';

/// Danh bạ khẩn cấp: danh sách liên hệ, nút sửa, xóa và thêm.
class EmergencyContactsCard extends StatelessWidget {
  final List<String> contacts;
  final VoidCallback onAdd;
  final ValueChanged<int> onEdit;
  final ValueChanged<int> onRemove;

  const EmergencyContactsCard({
    super.key,
    required this.contacts,
    required this.onAdd,
    required this.onEdit,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.ink800 : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.ink800;
    final accent = AppColors.primaryText(isDark);

    return Card(
      elevation: 1,
      color: cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Tiêu đề chiếm trọn một dòng; nút thêm nằm cuối danh sách.
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: Row(
                children: [
                  AppIcon(AppIcons.contacts, color: accent, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      Localization.translate('emergencyContactsTitle'),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: textColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (contacts.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Chưa có liên hệ khẩn cấp',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isDark ? AppColors.ink400 : AppColors.ink500,
                  ),
                ),
              )
            else
              ...List.generate(contacts.length, (i) {
                final c = EmergencyContactModel.fromStorageString(contacts[i]);
                return Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 0, 4),
                  child: Row(
                    children: [
                      const AppAvatar(radius: 20),
                      const SizedBox(width: 12),
                      // Tên ở trên, số điện thoại và quan hệ ngay dưới tên.
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              [
                                c.phone,
                                if (c.relationship.isNotEmpty) c.relationship,
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark
                                    ? AppColors.ink300
                                    : AppColors.ink600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: AppIcon(
                          AppIcons.edit,
                          size: 18,
                          color: isDark ? AppColors.ink300 : AppColors.ink600,
                        ),
                        tooltip: Localization.translate('editInfo'),
                        onPressed: () => onEdit(i),
                      ),
                      IconButton(
                        icon: AppIcon(
                          AppIcons.delete,
                          size: 18,
                          color: AppColors.dangerText(isDark),
                        ),
                        tooltip: Localization.translate('deleteRelative'),
                        onPressed: () => onRemove(i),
                      ),
                    ],
                  ),
                );
              }),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
              child: OutlinedButton.icon(
                onPressed: onAdd,
                style: OutlinedButton.styleFrom(
                  foregroundColor: accent,
                  side: BorderSide(
                    color: accent.withValues(alpha: 0.5),
                    width: 1.3,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: const StadiumBorder(),
                ),
                icon: AppIcon(AppIcons.userAdd, size: 16, color: accent),
                label: Text(
                  Localization.translate('addContactHint'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
