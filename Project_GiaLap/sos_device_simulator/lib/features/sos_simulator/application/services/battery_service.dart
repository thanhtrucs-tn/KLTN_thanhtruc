import 'package:battery_plus/battery_plus.dart';

/// Đọc pin thật của điện thoại. Bọc `battery_plus` để phần còn lại của app
/// không phụ thuộc trực tiếp vào plugin (giống [LocationService] bọc geolocator).
class BatteryService {
  final Battery _battery = Battery();

  /// Phần trăm pin hiện tại (0-100). Trả về null khi không đọc được
  /// (chạy trên desktop / web, hoặc emulator không có pin).
  Future<int?> getLevel() async {
    try {
      final level = await _battery.batteryLevel;
      // Một số máy trả về -1 khi chưa đọc được.
      if (level < 0 || level > 100) return null;
      return level;
    } catch (_) {
      return null;
    }
  }

  /// Phát một sự kiện mỗi khi trạng thái pin đổi: cắm sạc, rút sạc, đầy pin.
  /// Dùng để đọc lại mức pin ngay lập tức thay vì chờ lần đọc định kỳ.
  Stream<void> get onStateChanged =>
      _battery.onBatteryStateChanged.map<void>((_) {});
}
