import 'package:font_awesome_flutter/font_awesome_flutter.dart';

export 'package:font_awesome_flutter/font_awesome_flutter.dart'
    show FaIcon, FaIconData;

/// Toàn bộ icon của SOS Care, lấy từ Font Awesome (gói `font_awesome_flutter`).
///
/// Quy ước:
/// - Đặt tên theo CHỨC NĂNG (`sos`, `contacts`), không theo hình dạng. Đổi hình của một
///   chức năng chỉ cần sửa một dòng ở đây.
/// - Hiển thị bằng `AppIcon(AppIcons.xxx, size:, color:)` (ui/common/app_icon.dart, glyph căn giữa trong
///   khung vuông). KHÔNG dùng `Icon(...)` của Material hay emoji cho giao diện, để mọi nơi cùng một
///   họ icon, cùng độ dày nét.
/// - Toàn bộ dùng kiểu Solid (đặc). Gói font_awesome_flutter 11 trả kiểu Regular (viền) cho các tên
///   không có tiền tố, nên icon có cả hai kiểu phải ghi rõ `solidXxx` (có test kiểm tra điều này).
/// - Màu icon lấy từ `AppColors`.
/// - Kích thước thường dùng: 16 (trong nhãn/nút nhỏ), 20 (trong nút), 24 (thanh điều hướng,
///   tiêu đề), 28 trở lên (nút hành động lớn).
class AppIcons {
  AppIcons._();

  // --- Điều hướng & hệ thống ---
  static const FaIconData home = FontAwesomeIcons.solidHouse;

  /// Tab "Lịch sử".
  static const FaIconData alerts = FontAwesomeIcons.clockRotateLeft;
  static const FaIconData settings = FontAwesomeIcons.gear;

  /// Tab "Sức khỏe" (không dùng hình nhịp tim vì app không đo nhịp tim).
  static const FaIconData healthTab = FontAwesomeIcons.solidHeart;

  /// Tab "Bản đồ".
  static const FaIconData mapTab = FontAwesomeIcons.locationDot;
  static const FaIconData logout = FontAwesomeIcons.rightFromBracket;
  static const FaIconData search = FontAwesomeIcons.magnifyingGlass;
  static const FaIconData back = FontAwesomeIcons.arrowLeft;
  static const FaIconData backSoft = FontAwesomeIcons.chevronLeft;
  static const FaIconData chevronRight = FontAwesomeIcons.chevronRight;
  static const FaIconData close = FontAwesomeIcons.xmark;
  static const FaIconData menu = FontAwesomeIcons.bars;
  static const FaIconData expand =
      FontAwesomeIcons.upRightAndDownLeftFromCenter;

  // --- Hành động ---
  static const FaIconData add = FontAwesomeIcons.plus;
  static const FaIconData edit = FontAwesomeIcons.solidPenToSquare;
  static const FaIconData delete = FontAwesomeIcons.trash;
  static const FaIconData save = FontAwesomeIcons.solidFloppyDisk;
  static const FaIconData check = FontAwesomeIcons.check;
  static const FaIconData send = FontAwesomeIcons.solidPaperPlane;
  static const FaIconData camera = FontAwesomeIcons.solidCamera;
  static const FaIconData update = FontAwesomeIcons.download;

  // --- Trạng thái ---
  static const FaIconData checkCircle = FontAwesomeIcons.solidCircleCheck;
  static const FaIconData warning = FontAwesomeIcons.triangleExclamation;
  static const FaIconData error = FontAwesomeIcons.circleExclamation;
  static const FaIconData stop = FontAwesomeIcons.solidCircleStop;
  static const FaIconData offline = FontAwesomeIcons.plugCircleXmark;

  // --- SOS & thông báo ---
  /// Chức năng SOS / báo động khẩn cấp.
  static const FaIconData sos = FontAwesomeIcons.solidBell;

  /// Chuông thông báo, đổ chuông thiết bị.
  static const FaIconData notifications = FontAwesomeIcons.solidBell;
  static const FaIconData shareLocation = FontAwesomeIcons.shareNodes;
  static const FaIconData appLogo = FontAwesomeIcons.shieldHeart;

  // --- Con người & liên hệ ---
  static const FaIconData user = FontAwesomeIcons.solidUser;
  static const FaIconData userAdd = FontAwesomeIcons.userPlus;

  /// Liên hệ khẩn cấp / danh sách người thân.
  static const FaIconData contacts = FontAwesomeIcons.peopleGroup;
  static const FaIconData badge = FontAwesomeIcons.solidIdBadge;
  static const FaIconData birthday = FontAwesomeIcons.cakeCandles;

  // --- Liên lạc ---
  static const FaIconData phone = FontAwesomeIcons.phone;
  static const FaIconData message = FontAwesomeIcons.solidComment;
  static const FaIconData email = FontAwesomeIcons.solidEnvelope;
  static const FaIconData lock = FontAwesomeIcons.lock;

  /// Quét mã QR và đèn flash.
  static const FaIconData qr = FontAwesomeIcons.qrcode;
  static const FaIconData flash = FontAwesomeIcons.bolt;

  /// Hiện / ẩn mật khẩu.
  static const FaIconData eye = FontAwesomeIcons.solidEye;
  static const FaIconData eyeOff = FontAwesomeIcons.solidEyeSlash;
  static const FaIconData microphone = FontAwesomeIcons.microphone;
  static const FaIconData listen = FontAwesomeIcons.solidHeadphones;
  static const FaIconData hearingOff = FontAwesomeIcons.earDeaf;
  static const FaIconData volumeOn = FontAwesomeIcons.volumeHigh;
  static const FaIconData volumeOff = FontAwesomeIcons.volumeXmark;

  // --- Vị trí & bản đồ ---
  static const FaIconData location = FontAwesomeIcons.locationDot;
  static const FaIconData myLocation = FontAwesomeIcons.locationCrosshairs;
  static const FaIconData map = FontAwesomeIcons.solidMap;
  static const FaIconData directions = FontAwesomeIcons.diamondTurnRight;
  static const FaIconData hospital = FontAwesomeIcons.solidHospital;
  static const FaIconData clinic = FontAwesomeIcons.houseMedical;

  // --- Sức khỏe & thiết bị ---
  static const FaIconData health = FontAwesomeIcons.heartPulse;
  static const FaIconData heart = FontAwesomeIcons.solidHeart;
  static const FaIconData battery = FontAwesomeIcons.batteryFull;
  static const FaIconData wearable = FontAwesomeIcons.stopwatch;

  // --- Thời gian ---
  static const FaIconData calendar = FontAwesomeIcons.solidCalendar;
  static const FaIconData time = FontAwesomeIcons.solidClock;
  static const FaIconData timer = FontAwesomeIcons.solidHourglassHalf;
}
