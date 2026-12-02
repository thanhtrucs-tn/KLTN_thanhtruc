import 'package:flutter/material.dart';
import '../../../core/models/alert_model.dart';
import '../../../theme/app_icons.dart';
import '../../../theme/app_colors.dart';
import '../../../ui/common/app_icon.dart';

/// Khung nội dung cảnh báo: lời nhắn, người thân, thời gian, vị trí và thiết bị.
class AlertSummaryBox extends StatelessWidget {
  final AlertModel alert;
  final String deviceCode;

  const AlertSummaryBox({
    super.key,
    required this.alert,
    required this.deviceCode,
  });

  Widget _buildInfoRow(FaIconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(icon, color: Colors.white70, size: 16),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white30),
      ),
      child: Column(
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppIcon(AppIcons.warning, color: AppColors.butter, size: 16),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                  'CẢNH BÁO SỰ CỐ KHẨN CẤP',
                  style: TextStyle(
                    color: AppColors.butter,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            alert.message,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white24),
          const SizedBox(height: 8),

          // Các dòng chi tiết
          _buildInfoRow(AppIcons.user, 'Người thân', alert.elderlyName),
          _buildInfoRow(
            AppIcons.time,
            'Thời gian',
            '${alert.time.hour}:${alert.time.minute.toString().padLeft(2, '0')} (${alert.time.day}/${alert.time.month})',
          ),
          _buildInfoRow(
            AppIcons.location,
            'Vị trí sự cố',
            '${alert.latitude.toStringAsFixed(5)}, ${alert.longitude.toStringAsFixed(5)}',
          ),
          _buildInfoRow(AppIcons.wearable, 'Thiết bị đeo', deviceCode),
        ],
      ),
    );
  }
}
