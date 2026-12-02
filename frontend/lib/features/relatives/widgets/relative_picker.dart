import 'package:flutter/material.dart';
import '../../../core/models/elderly_model.dart';
import '../../../theme/app_colors.dart';
import '../../../core/state/app_state.dart';
import '../../../theme/app_icons.dart';
import '../../../core/l10n/localization.dart';
import 'add_relative_dialog.dart';
import '../../../ui/common/app_icon.dart';
import 'elderly_avatar.dart';

/// Hàng ảnh tròn để chọn người thân đang xem (dùng ở tab Bản đồ và Sức khỏe).
/// Viền mỗi ảnh theo trạng thái (đỏ: khẩn cấp, vàng: cảnh báo, xanh: bình thường, xám: mất kết nối);
/// người đang chọn có vòng ngoài đậm hơn. Chọn ở tab này thì tab kia cũng đổi theo.
class RelativePicker extends StatelessWidget {
  /// true khi đặt đè lên bản đồ: thêm nền trắng mờ để tên dễ đọc trên ảnh vệ tinh.
  final bool onMap;

  /// true: hiện cả khi chỉ có 1 người thân (Trang chủ). Mặc định ẩn khi dưới 2 người.
  final bool alwaysShow;

  /// true: thêm nút "+" cuối hàng để thêm người thân mới.
  final bool showAdd;

  const RelativePicker({
    super.key,
    this.onMap = false,
    this.alwaysShow = false,
    this.showAdd = false,
  });

  static Color statusColor(ElderlyModel e) {
    if (e.isOffline) return AppColors.ink400;
    switch (e.status) {
      case 'critical':
        return AppColors.danger;
      case 'warning':
        return AppColors.amber;
      default:
        return AppColors.ok;
    }
  }

  /// Tên gọi ngắn: từ cuối của họ tên ("Bà Nguyễn Thị Lan" → "Lan").
  static String shortName(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isEmpty ? name : parts.last;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState();
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final list = state.relativesForDisplay;
        final selectedId = state.selectedRelative?.id;
        if (list.length < (alwaysShow ? 1 : 2)) return const SizedBox.shrink();
        final strip = SizedBox(
          height: 84,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: list.length + (showAdd ? 1 : 0),
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (context, i) {
              if (i == list.length) {
                return _AddButton(onTap: () => AddRelativeDialog.show(context));
              }
              final e = list[i];
              final selected = e.id == selectedId;
              final color = statusColor(e);
              return Semantics(
                button: true,
                selected: selected,
                label: e.name,
                child: GestureDetector(
                  onTap: () => state.selectRelative(e.id),
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.white,
                          border: Border.all(
                            color: color,
                            width: selected ? 3.5 : 2,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: AppColors.softShadow,
                              blurRadius: 8,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: ElderlyAvatar(elderly: e, radius: 22),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        shortName(e.name),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          // Trên bản đồ có nền trắng nên chữ đậm; ngoài bản đồ ở chế độ tối thì chữ trắng.
                          color:
                              !onMap &&
                                  Theme.of(context).brightness ==
                                      Brightness.dark
                              ? AppColors.white
                              : AppColors.softInk,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
        if (!onMap) return strip;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.white.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.softShadow,
                  blurRadius: 12,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: strip,
            ),
          ),
        );
      },
    );
  }
}

/// Nút "+" cuối hàng chọn người thân.
class _AddButton extends StatelessWidget {
  final VoidCallback onTap;
  const _AddButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.primary : AppColors.royal;
    return Semantics(
      button: true,
      label: Localization.translate('homeAddRelative'),
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 53,
              height: 53,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark ? AppColors.ink800 : AppColors.royalSoft,
                border: Border.all(color: accent, width: 1.5),
              ),
              child: Center(
                child: AppIcon(AppIcons.add, size: 20, color: accent),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              Localization.translate('homeAddRelative'),
              style: TextStyle(
                fontSize: 12.5,
                color: isDark ? AppColors.ink300 : AppColors.softInkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
