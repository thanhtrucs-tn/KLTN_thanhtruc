import 'package:flutter/material.dart';
import '../../../core/l10n/localization.dart';
import '../../../theme/app_icons.dart';
import '../../../ui/common/app_icon.dart';

/// Thanh tiêu đề khẩn cấp: tên trạng thái, nút tắt tiếng và nút đóng.
class AlertHeaderBar extends StatelessWidget {
  final bool soundMuted;
  final VoidCallback onToggleSound;
  final VoidCallback onClose;

  const AlertHeaderBar({
    super.key,
    required this.soundMuted,
    required this.onToggleSound,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          const AppIcon(AppIcons.warning, color: Colors.white, size: 30),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              Localization.translate('statusCriticalText').toUpperCase(),
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
              ),
            ),
          ),
          IconButton(
            icon: AppIcon(
              soundMuted ? AppIcons.volumeOff : AppIcons.volumeOn,
              color: Colors.white,
              size: 24,
            ),
            onPressed: onToggleSound,
          ),
          // NÚT ĐÓNG (X) — luôn hiển thị ở góc trên cùng để user
          // có thể thoát ngay cả khi không scroll xuống thấy được nút "Đã xử lý".
          IconButton(
            icon: const AppIcon(AppIcons.close, color: Colors.white, size: 24),
            tooltip: 'Đóng',
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}
