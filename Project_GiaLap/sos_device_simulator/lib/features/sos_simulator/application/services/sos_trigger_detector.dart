import 'dart:math' as math;

/// Đếm số lần một sự kiện xảy ra trong một khoảng thời gian ngắn.
///
/// Ví dụ: 3 lần trong 2 giây. Mỗi lần [add] trả về `true` khi vừa đủ số lần;
/// khi đó bộ đếm được xóa để lần nhấn tiếp theo bắt đầu đếm lại từ đầu.
class BurstCounter {
  final int requiredCount;
  final Duration window;
  final List<DateTime> _hits = [];

  BurstCounter({required this.requiredCount, required this.window});

  bool add(DateTime at) {
    _hits.add(at);
    _hits.removeWhere((hit) => at.difference(hit) > window);
    if (_hits.length >= requiredCount) {
      _hits.clear();
      return true;
    }
    return false;
  }

  void reset() => _hits.clear();
}

/// Biến các sự kiện thô của điện thoại thành tín hiệu "người dùng muốn gửi SOS".
///
/// Không phụ thuộc plugin nào nên test được bằng `flutter test` thường.
/// [SosTaskHandler] đưa sự kiện vào, class này chỉ trả lời có kích hoạt hay không.
class SosTriggerDetector {
  /// Nút nguồn: mỗi lần bấm làm màn hình bật hoặc tắt.
  /// 3 lần trong 2 giây (không dùng 5 lần vì Android 12+ đã dành 5 lần
  /// cho tính năng Emergency SOS của hệ thống).
  final BurstCounter _powerPresses = BurstCounter(
    requiredCount: 3,
    window: const Duration(seconds: 2),
  );

  /// Lắc: 3 cú lắc mạnh trong 1,5 giây.
  final BurstCounter _shakes = BurstCounter(
    requiredCount: 3,
    window: const Duration(milliseconds: 1500),
  );

  /// Gia tốc (đã trừ trọng lực, m/s²) tính là một cú lắc mạnh.
  /// Đi bộ thường dưới 10, lắc mạnh tay khoảng 20-40. Chỉnh khi thử máy thật.
  static const double shakeThreshold = 25;

  /// Hai cú lắc cách nhau ít nhất chừng này mới tính là hai lần,
  /// vì một cú lắc tạo ra nhiều mẫu cảm biến liên tiếp vượt ngưỡng.
  static const Duration _shakeGap = Duration(milliseconds: 250);

  DateTime? _lastShakeAt;

  /// Gọi mỗi khi màn hình bật hoặc tắt.
  bool onScreenToggled(DateTime at) => _powerPresses.add(at);

  /// Gọi với mỗi mẫu gia tốc kế (userAccelerometer: đã bỏ trọng lực).
  bool onAcceleration(double x, double y, double z, DateTime at) {
    final magnitude = math.sqrt(x * x + y * y + z * z);
    if (magnitude < shakeThreshold) return false;

    final last = _lastShakeAt;
    if (last != null && at.difference(last) < _shakeGap) return false;
    _lastShakeAt = at;

    return _shakes.add(at);
  }

  void reset() {
    _powerPresses.reset();
    _shakes.reset();
    _lastShakeAt = null;
  }
}
