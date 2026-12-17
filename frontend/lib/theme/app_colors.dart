import 'package:flutter/material.dart';

/// Hệ thống màu dùng chung của SOS Care. KHÔNG khai báo màu trực tiếp trong
/// màn hình/widget: lấy từ đây (hoặc từ `Theme.of(context)` nếu là màu theme).
///
/// Bảng màu chính thức: https://coolors.co/42cafd-66b3ba-8eb19d-f6efa6-f0d2d1
///
/// Cách dùng các nhóm màu (mỗi nhóm có 4 biến thể):
/// - màu gốc (`primary`, `secondary`, `success`, `warning`): dùng làm NỀN/khối màu
///   (nút, badge, thanh, chấm trạng thái). Chữ trên nền này dùng `onPrimary`... để đạt độ tương phản.
/// - `xxxDeep`: bản đậm cùng tông, dùng cho CHỮ và ICON đặt trên nền trắng/sáng
///   (màu gốc quá nhạt: cyan/teal/sage trên nền trắng chỉ đạt 1.9 đến 2.4:1, chuẩn đọc được là 4.5:1).
/// - `xxxSoft`: bản rất nhạt, dùng làm NỀN thẻ/vùng nhấn.
///
/// Riêng nguy hiểm/SOS dùng đỏ đậm (`danger`) với chữ trắng, KHÔNG dùng hồng pastel
/// để truyền đạt mức khẩn cấp; hồng `blush` chỉ làm nền nhấn nhẹ.
class AppColors {
  AppColors._();

  // ---------------------------------------------------------------------
  // 1. Bảng màu gốc (coolors.co/42cafd-66b3ba-8eb19d-f6efa6-f0d2d1)
  // ---------------------------------------------------------------------
  static const Color cyan = Color(0xFF42CAFD);
  static const Color teal = Color(0xFF66B3BA);
  static const Color sage = Color(0xFF8EB19D);
  static const Color butter = Color(0xFFF6EFA6);
  static const Color blush = Color(0xFFF0D2D1);

  // ---------------------------------------------------------------------
  // 2. Màu theo vai trò
  // ---------------------------------------------------------------------

  /// Hành động chính, liên kết, icon nổi bật.
  static const Color primary = cyan;

  /// Chữ/icon đặt TRÊN nền `primary` (7.9:1).
  static const Color onPrimary = Color(0xFF0F2A3A);

  /// Chữ/icon màu primary đặt trên nền trắng (5.2:1).
  static const Color primaryDeep = Color(0xFF0A74A0);
  static const Color primarySoft = Color(0xFFE6F7FE);

  /// Thành phần phụ, thông tin tài khoản, khu vực tạo cảm giác tin cậy.
  static const Color secondary = teal;
  static const Color onSecondary = Color(0xFF0F2A3A);
  static const Color secondaryDeep = Color(0xFF2F6E76);
  static const Color secondarySoft = Color(0xFFE9F3F4);

  /// Thành công, hoạt động bình thường, thông tin tích cực.
  static const Color success = sage;
  static const Color onSuccess = Color(0xFF10261A);

  /// Chữ/icon, hoặc nền đặc kèm chữ trắng (snackbar thành công): 6:1.
  static const Color successDeep = Color(0xFF3F6D55);
  static const Color successSoft = Color(0xFFEAF2ED);

  /// Trạng thái thiết bị Online: xanh lá đọt chuối. Tách riêng khỏi `success`
  /// (sage) vì sage quá xám, khó phân biệt với Offline.
  static const Color online = Color(0xFF8CC63F);

  /// Chữ Online trên nền trắng/`onlineSoft` (5.1:1).
  static const Color onlineDeep = Color(0xFF4A7A12);
  static const Color onlineSoft = Color(0xFFF0F8E4);

  /// Cảnh báo nhẹ, thông tin cần chú ý.
  static const Color warning = butter;
  static const Color onWarning = Color(0xFF3D2F00);
  static const Color warningDeep = Color(0xFF6B5200);

  /// Chấm/thanh/viền báo cảnh báo trên nền trắng (đạt 3:1 cho đối tượng đồ họa).
  static const Color warningStrong = Color(0xFFA88B00);

  /// Nguy hiểm / SOS thật sự: đỏ đậm + chữ trắng (4.8:1). Phải luôn nổi bật hơn mọi màu khác.
  static const Color danger = Color(0xFFD92D20);
  static const Color onDanger = Colors.white;

  /// Chữ/icon đỏ trên nền trắng hoặc trên nền `dangerSoft`.
  static const Color dangerDeep = Color(0xFFB42318);

  /// Hồng pastel: nền nhấn cho khối nguy hiểm (chữ trên đó phải là `dangerDeep`).
  static const Color dangerSoft = blush;

  /// Đỏ sáng hơn cho chữ/icon nguy hiểm trên nền TỐI (6.4:1).
  static const Color dangerOnDark = Color(0xFFFF7A70);

  /// Nền tối ngả đỏ cho các màn hình báo động toàn màn hình.
  static const Color dangerNight = Color(0xFF2A0A0A);

  // ---------------------------------------------------------------------
  // 3. Màu trung tính (nền, chữ, viền). Thang xám ngả xanh để hợp với bảng màu.
  // ---------------------------------------------------------------------
  static const Color ink900 = Color(0xFF0F172A);
  static const Color ink800 = Color(0xFF1E293B);
  static const Color ink700 = Color(0xFF334155);
  static const Color ink600 = Color(0xFF475569);

  /// Chữ phụ trên nền sáng (4.8:1). Đừng dùng màu nhạt hơn cho chữ.
  static const Color ink500 = Color(0xFF64748B);

  /// Chỉ dùng cho icon trang trí, viền, trạng thái vô hiệu hóa, chữ trên nền tối.
  static const Color ink400 = Color(0xFF94A3B8);
  static const Color ink300 = Color(0xFFCBD5E1);
  static const Color ink200 = Color(0xFFE2E8F0);
  static const Color ink100 = Color(0xFFF1F5F9);
  static const Color ink50 = Color(0xFFF8FAFC);
  static const Color white = Colors.white;

  /// Nền avatar mặc định (xám nhạt) và hình người trắng.
  static const Color avatarBackground = Color(0xFFCDD2D8);
  static const Color avatarFigure = Colors.white;

  /// Bóng đổ và lớp phủ.
  static const Color shadow = Color(0x33000000);
  static const Color shadowSoft = Color(0x1A000000);
  static const Color scrim = Color(0x40000000);

  /// Lớp tối phủ màn hình khi hướng dẫn người dùng mới (xanh đậm, 66% đục), chừa ô sáng quanh nút đang chỉ.
  static const Color tourDim = Color(0xA810244A);

  // ---------------------------------------------------------------------
  // 3b. Giao diện "mềm" (nền xanh nhạt + thẻ trắng) dùng cho các màn chính
  // ---------------------------------------------------------------------

  /// Xanh đậm cho nút chính, tab đang chọn, số liệu nổi bật trong giao diện mềm (5.2:1 trên trắng).
  static const Color royal = Color(0xFF2563EB);
  static const Color royalSoft = Color(0xFFDCE8FF);

  /// Hai đầu gradient nền màn hình (trên → dưới).
  static const Color softBgTop = Color(0xFFE4EDFF);
  static const Color softBgBottom = Color(0xFFF7FAFF);

  /// Cam hổ phách cho mức "cảnh báo" trong giao diện mềm (thay cho vàng ngả rêu của `warning*`):
  /// [amber] cho viền/chấm/icon lớn, [amberDeep] cho chữ và icon trên nền sáng (5:1), [amberSoft] làm nền.
  static const Color amber = Color(0xFFF59E0B);
  static const Color amberDeep = Color(0xFFB45309);
  static const Color amberSoft = Color(0xFFFFF1D6);

  /// Xanh lá "ổn" cho giao diện mềm (thay cho xanh rêu của `online*`): [ok] cho chấm/viền/icon lớn,
  /// [okDeep] cho chữ và icon trên nền sáng (5:1).
  static const Color ok = Color(0xFF22A55B);
  static const Color okDeep = Color(0xFF15803D);

  /// Bốn màu logo Google, chỉ dùng để vẽ chữ "G" ở nút đăng nhập.
  static const Color googleRed = Color(0xFFEA4335);
  static const Color googleYellow = Color(0xFFFBBC05);
  static const Color googleGreen = Color(0xFF34A853);
  static const Color googleBlue = Color(0xFF4285F4);

  /// Chữ chính / phụ trên nền mềm.
  static const Color softInk = Color(0xFF10244A);
  static const Color softInkMuted = Color(0xFF5B6B8C);

  /// Viền, đường kẻ trên nền mềm.
  static const Color softLine = Color(0xFFE3EAF7);

  /// Bóng của thẻ mềm.
  static const Color softShadow = Color(0x1F3C64C8);

  // ---------------------------------------------------------------------
  // 4. Chọn màu chữ/icon theo nền sáng hoặc tối
  // ---------------------------------------------------------------------
  static Color primaryText(bool isDark) => isDark ? primary : primaryDeep;
  static Color secondaryText(bool isDark) => isDark ? secondary : secondaryDeep;
  static Color successText(bool isDark) => isDark ? success : successDeep;
  static Color onlineText(bool isDark) => isDark ? online : onlineDeep;
  static Color warningText(bool isDark) => isDark ? butter : warningDeep;
  static Color dangerText(bool isDark) => isDark ? dangerOnDark : dangerDeep;
  static Color mutedText(bool isDark) => isDark ? ink400 : ink500;
}
