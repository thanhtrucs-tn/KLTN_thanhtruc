import 'package:flutter/widgets.dart';

/// Một bước của hướng dẫn: chỉ vào [target] (nếu có) và hiện chữ [titleKey]/[bodyKey]
/// (khoá trong localization.dart).
class TourStep {
  const TourStep({
    required this.id,
    required this.titleKey,
    required this.bodyKey,
    this.target,
    this.tabBefore,
    this.when,
    this.interactive = false,
    this.nextKey = 'tourNext',
  });

  final String id;
  final String titleKey;
  final String bodyKey;

  /// Nút thật cần chỉ vào. Null = bước giới thiệu/kết thúc, nằm giữa màn hình.
  final GlobalKey? target;

  /// Chuyển sang tab này trước khi đo vị trí (chỉ dùng khi bắt buộc, ví dụ dòng trong Cài đặt).
  final int? tabBefore;

  /// Điều kiện để bước này xuất hiện. Không đạt thì bỏ qua (ví dụ chưa có người thân thì không có thẻ trạng thái).
  final bool Function()? when;

  /// true: vùng sáng cho bấm xuyên qua, để người dùng bấm thật vào nút.
  final bool interactive;

  /// Khoá chữ của nút chính ở bong bóng.
  final String nextKey;
}
