/// Application-wide constants that do not depend on external services.
class AppConstants {
  const AppConstants._();

  /// Display name of the application.
  static const String appName = 'SOS Device Simulator';

  /// Default simulated device identifier.
  static const String defaultDeviceId = 'SOS-DEVICE-001';

  /// Default elderly identifier associated with the simulated device.
  static const String defaultElderlyId = 'ELDERLY-001';

  /// Default GPS coordinates used when the location service is unavailable.
  static const double defaultLatitude = 10.762622;
  static const double defaultLongitude = 106.660172;

  /// Khoảng thời gian đọc lại pin điện thoại. Ngoài ra pin còn được đọc ngay
  /// khi cắm / rút sạc, nên đây chỉ là lớp dự phòng cho pin tụt dần.
  static const Duration batterySyncInterval = Duration(seconds: 30);
}
