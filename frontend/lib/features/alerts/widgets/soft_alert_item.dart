import 'package:flutter/material.dart';
import '../../../core/models/alert_model.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_icons.dart';
import '../../../core/l10n/localization.dart';
import '../../../ui/common/app_icon.dart';
import '../../../ui/common/motion.dart';
import '../../../ui/cards/soft_card.dart';

/// Một dòng cảnh báo trong tab Lịch sử, kiểu thẻ mềm: vòng tròn icon theo loại sự cố,
/// tiêu đề + "người thân • nơi xảy ra", giờ ở bên phải kèm chấm đỏ nếu chưa xử lý.
/// [isLatest]: cảnh báo mới nhất còn chưa xử lý, chấm đỏ nhấp nháy.
/// [unread]: chưa đọc thì thẻ nổi bật (vạch xanh, chữ đậm); đã đọc và đã xác nhận xử lý thì mờ đi.
class SoftAlertItem extends StatelessWidget {
  final AlertModel alert;
  final VoidCallback onTap;
  final bool isLatest;
  final bool unread;

  const SoftAlertItem({
    super.key,
    required this.alert,
    required this.onTap,
    this.isLatest = false,
    this.unread = false,
  });

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// Hôm nay: giờ (09:24); hôm qua: "Hôm qua"; cũ hơn: ngày/tháng (29/11).
  static String _when(DateTime t) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(t.year, t.month, t.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return '${_two(t.hour)}:${_two(t.minute)}';
    if (diff == 1) return Localization.translate('alYesterday');
    return '${_two(t.day)}/${_two(t.month)}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final critical = alert.urgency == 'critical';
    // Chữ đen hết (kể cả cảnh báo khẩn cấp); màu đỏ chỉ dành cho icon và chấm.
    final ink = isDark ? AppColors.white : AppColors.ink900;
    final muted = isDark ? AppColors.ink300 : AppColors.ink700;
    final titleColor = ink;

    final card = SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Chưa đọc: vạch xanh đậm ở mép trái thẻ.
          if (unread)
            Positioned(
              left: -14,
              top: 6,
              bottom: 6,
              width: 4,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: isDark ? AppColors.primary : AppColors.royal,
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(4),
                  ),
                ),
              ),
            ),
          Row(
            children: [
              _badge(isDark, critical),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alert.message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: unread ? FontWeight.w800 : FontWeight.w500,
                        color: titleColor,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${alert.elderlyName} • ${alert.locationName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _when(alert.time),
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                  if (!alert.acknowledged) ...[
                    const SizedBox(width: 6),
                    PulseRing(
                      size: 8,
                      color: AppColors.danger,
                      active: isLatest,
                      period: const Duration(milliseconds: 1100),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.danger,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ],
      ),
    );

    // Chỉ làm mờ cảnh báo đã đọc VÀ đã xác nhận xử lý. Đã đọc mà chưa xác nhận thì vẫn rõ nét
    // (kèm chấm đỏ), kẻo trông như đã xử lý xong.
    final handled = alert.acknowledged && !unread;
    return AnimatedOpacity(
      opacity: handled ? 0.72 : 1,
      duration: const Duration(milliseconds: 250),
      child: card,
    );
  }

  /// Vòng tròn icon theo loại: SOS thủ công (chữ SOS đỏ), té ngã, vượt vùng, chỉ số, còn lại theo mức độ.
  Widget _badge(bool isDark, bool critical) {
    final FaIconData icon;
    switch (alert.type) {
      case 'geofence':
        icon = AppIcons.location;
      case 'vital':
        icon = AppIcons.health;
      case 'fall':
        icon = AppIcons.error;
      default:
        icon = critical ? AppIcons.error : AppIcons.warning;
    }
    final Color bg = critical
        ? (alert.type == 'manual'
              ? AppColors.danger
              : (isDark ? AppColors.dangerNight : AppColors.dangerSoft))
        : (isDark ? AppColors.ink700 : AppColors.amberSoft);
    final Color fg = critical
        ? (alert.type == 'manual'
              ? AppColors.onDanger
              : AppColors.dangerText(isDark))
        : (isDark ? AppColors.amber : AppColors.amberDeep);
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Center(
        child: alert.type == 'manual' && critical
            ? Text(
                'SOS',
                style: TextStyle(
                  color: fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .3,
                ),
              )
            : AppIcon(icon, size: 22, color: fg),
      ),
    );
  }
}
