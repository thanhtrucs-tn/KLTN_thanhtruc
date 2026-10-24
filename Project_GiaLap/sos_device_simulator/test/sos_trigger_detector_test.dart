import 'package:flutter_test/flutter_test.dart';
import 'package:sos_device_simulator/features/sos_simulator/application/services/sos_trigger_detector.dart';

void main() {
  final t0 = DateTime(2026, 1, 1, 8);
  DateTime at(int ms) => t0.add(Duration(milliseconds: ms));

  group('Nút nguồn', () {
    test('3 lần trong 2 giây thì kích hoạt', () {
      final detector = SosTriggerDetector();
      expect(detector.onScreenToggled(at(0)), isFalse);
      expect(detector.onScreenToggled(at(500)), isFalse);
      expect(detector.onScreenToggled(at(1000)), isTrue);
    });

    test('3 lần nhưng cách nhau quá 2 giây thì không kích hoạt', () {
      final detector = SosTriggerDetector();
      detector.onScreenToggled(at(0));
      detector.onScreenToggled(at(1500));
      expect(detector.onScreenToggled(at(3000)), isFalse);
    });

    test('đã kích hoạt thì đếm lại từ đầu', () {
      final detector = SosTriggerDetector();
      detector.onScreenToggled(at(0));
      detector.onScreenToggled(at(300));
      detector.onScreenToggled(at(600));
      expect(detector.onScreenToggled(at(900)), isFalse);
    });
  });

  group('Lắc máy', () {
    const strong = SosTriggerDetector.shakeThreshold + 5;

    test('3 cú lắc mạnh trong 1,5 giây thì kích hoạt', () {
      final detector = SosTriggerDetector();
      expect(detector.onAcceleration(strong, 0, 0, at(0)), isFalse);
      expect(detector.onAcceleration(0, strong, 0, at(400)), isFalse);
      expect(detector.onAcceleration(0, 0, strong, at(800)), isTrue);
    });

    test('rung nhẹ (đi bộ) không kích hoạt', () {
      final detector = SosTriggerDetector();
      for (var ms = 0; ms < 3000; ms += 100) {
        expect(detector.onAcceleration(6, 4, 3, at(ms)), isFalse);
      }
    });

    test('nhiều mẫu liên tiếp của cùng một cú lắc chỉ tính là một', () {
      final detector = SosTriggerDetector();
      expect(detector.onAcceleration(strong, 0, 0, at(0)), isFalse);
      expect(detector.onAcceleration(strong, 0, 0, at(20)), isFalse);
      expect(detector.onAcceleration(strong, 0, 0, at(40)), isFalse);
    });
  });
}
