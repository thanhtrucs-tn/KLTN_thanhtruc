import 'package:flutter/widgets.dart';

/// Các GlobalKey gắn vào nút thật để hướng dẫn biết chỗ cần chỉ.
/// Mỗi key chỉ được gắn vào ĐÚNG MỘT widget đang hiển thị (gắn hai nơi cùng lúc sẽ báo lỗi).
abstract final class TourKeys {
  /// Nút "Thêm người thân đầu tiên" ở thẻ trống của Trang chủ.
  static final addRelative = GlobalKey(debugLabel: 'tour-add-relative');

  /// Cụm số liệu + khối "Trạng thái hiện tại". Gắn vào AnimatedSwitcher bọc ngoài
  /// (không gắn vào StatusCard) vì lúc đổi người thân thì khối cũ và mới cùng tồn tại ~0,3 giây.
  static final status = GlobalKey(debugLabel: 'tour-status');

  /// Nút nhanh "Quản lý thiết bị" và "Cảnh báo khẩn cấp".
  static final device = GlobalKey(debugLabel: 'tour-device');
  static final sos = GlobalKey(debugLabel: 'tour-sos');

  /// Các tab ở thanh dưới, khoá theo chỉ số tab (1 Bản đồ, 3 Lịch sử, 4 Cài đặt).
  static final Map<int, GlobalKey> tabs = {
    1: GlobalKey(debugLabel: 'tour-tab-map'),
    3: GlobalKey(debugLabel: 'tour-tab-alerts'),
    4: GlobalKey(debugLabel: 'tour-tab-settings'),
  };

  /// Dòng "Hướng dẫn sử dụng" trong Cài đặt.
  static final guideRow = GlobalKey(debugLabel: 'tour-guide-row');
}
