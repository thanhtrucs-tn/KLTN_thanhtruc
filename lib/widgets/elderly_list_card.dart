import 'package:flutter/material.dart';
import '../models/elderly_model.dart';
import '../utils/localization.dart';
import 'elderly_card_content.dart';
import '../utils/app_colors.dart';

/// Card hiển thị thông tin người cao tuổi trong danh sách Home.
///
/// Card được bọc trong [ReorderableDelayedDragStartListener] ở ngoài, nên
/// người dùng có thể nhấn giữ bất kỳ đâu trên thẻ để bắt đầu kéo thả.
///
/// Phần nội dung dùng [GestureDetector] với [HitTestBehavior.translucent] để
/// tap mở chi tiết mà không cạnh tranh gesture nhấn giữ của listener cha.
///
/// Viền thẻ trung tính; chỉ khi người thân có dấu hiệu cảnh báo (Khẩn cấp hoặc
/// Cảnh báo) thì viền đỏ để nổi bật.
class ElderlyListCard extends StatelessWidget {
  final ElderlyModel elderly;
  final VoidCallback onTap;

  const ElderlyListCard({
    super.key,
    required this.elderly,
    required this.onTap,
  });

  static const Color _alertBorder = AppColors.danger;

  @override
  Widget build(BuildContext context) {
    final (_, statusDotColor, statusText) = _resolveStatus();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasAlert = !elderly.isOffline &&
        (elderly.status == 'critical' || elderly.status == 'warning');

    final content = Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: hasAlert
              ? _alertBorder
              : (isDark ? Colors.white12 : AppColors.ink300),
          width: hasAlert ? 2 : 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: ElderlyCardContent(
              elderly: elderly,
              statusDotColor: statusDotColor,
              statusText: statusText,
            ),
          ),
        ),
      ),
    );

    return content;
  }

  (Color, Color, String) _resolveStatus() {
    if (elderly.isOffline) {
      return (
        AppColors.ink400,
        AppColors.ink500,
        Localization.translate('statusOffline'),
      );
    }
    if (elderly.status == 'critical') {
      return (
        AppColors.danger,
        AppColors.danger,
        Localization.translate('statusCriticalText'),
      );
    }
    if (elderly.status == 'warning') {
      return (
        AppColors.warningStrong,
        AppColors.warningStrong,
        Localization.translate('statusWarningText'),
      );
    }
    return (
      AppColors.ink300,
      AppColors.success,
      Localization.translate('statusSafeText'),
    );
  }
}
