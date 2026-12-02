import 'package:flutter/material.dart';
import '../../../ui/avatar/app_avatar.dart';
import '../../../theme/app_icons.dart';
import '../../../theme/app_colors.dart';
import '../../../ui/common/app_icon.dart';

/// Một dòng trong danh sách liên hệ khẩn cấp.
class ContactListItem extends StatelessWidget {
  final String? avatarUrl;
  final String name;
  final String relationship;
  final String phone;
  final VoidCallback onCallTap;

  const ContactListItem({
    super.key,
    this.avatarUrl,
    required this.name,
    required this.relationship,
    required this.phone,
    required this.onCallTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            AppAvatar(imageUrl: avatarUrl, radius: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    '$relationship • $phone',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.ink500,
                    ),
                  ),
                ],
              ),
            ),
            ElevatedButton.icon(
              onPressed: onCallTap,
              icon: const AppIcon(AppIcons.phone, size: 14),
              label: const Text('Gọi', style: TextStyle(fontSize: 12)),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
