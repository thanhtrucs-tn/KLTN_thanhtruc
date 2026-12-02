import 'package:flutter/material.dart';
import '../../../core/models/elderly_model.dart';
import '../../../theme/app_icons.dart';
import '../../../theme/app_colors.dart';
import '../../../ui/common/app_icon.dart';

/// Hai nút gọi: gọi người thân (liên hệ đầu tiên) và gọi cứu hộ.
class EmergencyActions extends StatelessWidget {
  final ElderlyModel relative;

  const EmergencyActions({super.key, required this.relative});

  /// Gọi điện thoại khẩn cấp (Mô phỏng gọi thoại trên desktop/simulators)
  void _makeCall(BuildContext context, String phoneNumber) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const AppIcon(AppIcons.phone, color: AppColors.primaryDeep),
            const SizedBox(width: 8),
            const Text('Cuộc gọi SOS Care'),
          ],
        ),
        content: Text(
          'Hệ thống đang kết nối cuộc gọi thoại khẩn cấp tới số:\n$phoneNumber',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Nút gọi điện người thân
        Expanded(
          child: ElevatedButton.icon(
            onPressed: () => _makeCall(
              context,
              // Lấy SĐT từ chuỗi "Tên: SĐT" (phần tử thứ 2 của record).
              ElderlyModel.splitContact(relative.emergencyContacts.first).$2,
            ),
            icon: const AppIcon(AppIcons.phone),
            label: const Text('Gọi người thân'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onPrimary,
              padding: const EdgeInsets.symmetric(vertical: 14),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        // Nút gọi cứu hộ / số liên hệ khác
        Expanded(
          child: ElevatedButton.icon(
            onPressed: () => _makeCall(
              context,
              relative.emergencyContacts.length > 1
                  ? ElderlyModel.splitContact(relative.emergencyContacts[1]).$2
                  : '115',
            ),
            icon: const AppIcon(AppIcons.shareLocation),
            label: const Text('Gọi cứu hộ (115)'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.butter,
              foregroundColor: AppColors.onWarning,
              padding: const EdgeInsets.symmetric(vertical: 14),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
