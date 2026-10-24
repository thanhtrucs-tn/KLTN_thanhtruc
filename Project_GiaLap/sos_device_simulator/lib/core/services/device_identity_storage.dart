import 'package:shared_preferences/shared_preferences.dart';

/// Thông tin thiết bị được lưu xuống bộ nhớ máy.
///
/// Màn hình chính (Riverpod) và foreground service ([SosTaskHandler]) chạy ở
/// hai isolate khác nhau, không dùng chung biến trong RAM. Cả hai cùng đọc /
/// ghi qua class này để service ở nền biết mã thiết bị, trạng thái Online và
/// vị trí gần nhất.
class StoredDeviceIdentity {
  final String deviceId;
  final String elderlyId;
  final bool isOnline;
  final double? latitude;
  final double? longitude;

  const StoredDeviceIdentity({
    required this.deviceId,
    required this.elderlyId,
    required this.isOnline,
    this.latitude,
    this.longitude,
  });
}

class DeviceIdentityStorage {
  static const _deviceIdKey = 'sos.deviceId';
  static const _elderlyIdKey = 'sos.elderlyId';
  static const _isOnlineKey = 'sos.isOnline';
  static const _latitudeKey = 'sos.latitude';
  static const _longitudeKey = 'sos.longitude';
  static const _lastSentBatteryKey = 'sos.lastSentBattery';

  /// Trả về null nếu chưa từng lưu (lần đầu cài app).
  Future<StoredDeviceIdentity?> load() async {
    final prefs = await SharedPreferences.getInstance();
    // reload(): đọc lại giá trị mới nhất mà isolate kia vừa ghi,
    // vì SharedPreferences có cache riêng trong từng isolate.
    await prefs.reload();
    final deviceId = prefs.getString(_deviceIdKey);
    final elderlyId = prefs.getString(_elderlyIdKey);
    if (deviceId == null || elderlyId == null) return null;
    return StoredDeviceIdentity(
      deviceId: deviceId,
      elderlyId: elderlyId,
      isOnline: prefs.getBool(_isOnlineKey) ?? true,
      latitude: prefs.getDouble(_latitudeKey),
      longitude: prefs.getDouble(_longitudeKey),
    );
  }

  Future<void> saveIdentity({
    required String deviceId,
    required String elderlyId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_deviceIdKey, deviceId);
    await prefs.setString(_elderlyIdKey, elderlyId);
  }

  Future<void> saveOnline(bool isOnline) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_isOnlineKey, isOnline);
  }

  Future<void> saveLocation(double latitude, double longitude) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_latitudeKey, latitude);
    await prefs.setDouble(_longitudeKey, longitude);
  }

  /// Mức pin gần nhất đã gửi lên backend thành công, hoặc null nếu chưa gửi lần nào.
  /// Màn hình và foreground service cùng dùng giá trị này để không gửi trùng.
  Future<int?> loadLastSentBattery() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return prefs.getInt(_lastSentBatteryKey);
  }

  Future<void> saveLastSentBattery(int percent) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastSentBatteryKey, percent);
  }
}
