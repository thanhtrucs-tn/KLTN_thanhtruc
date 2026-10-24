import 'dart:async';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import 'package:screen_state/screen_state.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/device_identity_storage.dart';
import '../../../../core/services/dio_client.dart';
import '../../data/repositories/sos_simulator_mock_data_source.dart';
import '../../data/repositories/sos_simulator_remote_data_source.dart';
import '../../data/repositories/sos_simulator_repository_impl.dart';
import '../../domain/repositories/sos_simulator_repository.dart';
import 'battery_service.dart';
import 'sos_trigger_detector.dart';

/// Điểm vào của foreground service. Android gọi hàm này trong một isolate
/// mới, nên phải là hàm top-level và có `@pragma('vm:entry-point')` để không
/// bị xóa khi build release.
@pragma('vm:entry-point')
void startSosTriggerTask() {
  FlutterForegroundTask.setTaskHandler(SosTaskHandler());
}

/// Chạy nền trong foreground service: nghe nút nguồn + gia tốc kế, đếm ngược
/// cho người dùng kịp hủy, rồi gửi `POST /api/sos` giống hệt nút SOS trên màn hình.
///
/// Chạy ở isolate riêng: không truy cập được Riverpod / DeviceStatusNotifier.
/// Mã thiết bị và trạng thái Online đọc từ [DeviceIdentityStorage].
class SosTaskHandler extends TaskHandler {
  static const cancelButtonId = 'cancel_sos';

  /// Thời gian chờ trước khi gửi, để người dùng bấm "Hủy" nếu lỡ tay.
  static const countdownSeconds = 5;

  /// Sau một lần kích hoạt, bỏ qua mọi kích hoạt mới trong khoảng này.
  static const cooldown = Duration(seconds: 30);

  static const idleTitle = 'SOS đang sẵn sàng';
  static const idleText = 'Nhấn nút nguồn 3 lần hoặc lắc mạnh để gửi SOS';

  final SosTriggerDetector _detector = SosTriggerDetector();
  final DeviceIdentityStorage _storage = DeviceIdentityStorage();
  final BatteryService _batteryService = BatteryService();
  late final SosSimulatorRepository _repository;

  StreamSubscription<ScreenStateEvent>? _screenSub;
  StreamSubscription<UserAccelerometerEvent>? _accelSub;
  Timer? _countdownTimer;
  int _secondsLeft = 0;
  DateTime? _lastTriggeredAt;
  bool _sending = false;
  bool _syncingBattery = false;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    _repository = ApiConfig.useMock
        ? SosSimulatorRepositoryImpl.mock(const SosSimulatorMockDataSource())
        : SosSimulatorRepositoryImpl.remote(
            SosSimulatorRemoteDataSource(DioClient.create().dio),
          );

    // Nút nguồn: Android không cho app bắt phím nguồn trực tiếp, nhưng mỗi lần
    // bấm thì màn hình bật/tắt. Chỉ đếm SCREEN_ON và SCREEN_OFF, bỏ qua
    // "mở khóa" (USER_PRESENT) vì nó đi kèm SCREEN_ON và sẽ bị đếm hai lần.
    _screenSub = Screen().screenStateStream.listen((event) {
      if (event == ScreenStateEvent.screenUnlocked) return;
      if (_detector.onScreenToggled(DateTime.now())) {
        _trigger('nhấn nút nguồn 3 lần');
      }
    });

    _accelSub = userAccelerometerEventStream(
      samplingPeriod: SensorInterval.gameInterval,
    ).listen((event) {
      if (_detector.onAcceleration(event.x, event.y, event.z, DateTime.now())) {
        _trigger('lắc máy');
      }
    });
  }

  void _trigger(String reason) {
    if (_countdownTimer != null || _sending) return;
    final last = _lastTriggeredAt;
    if (last != null && DateTime.now().difference(last) < cooldown) return;
    _lastTriggeredAt = DateTime.now();

    _secondsLeft = countdownSeconds;
    _showCountdown(reason);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _secondsLeft--;
      if (_secondsLeft <= 0) {
        timer.cancel();
        _countdownTimer = null;
        // ignore: discarded_futures
        _sendSos();
      } else {
        _showCountdown(reason);
      }
    });
  }

  void _showCountdown(String reason) {
    FlutterForegroundTask.updateService(
      notificationTitle: 'Gửi SOS sau $_secondsLeft giây',
      notificationText: 'Phát hiện $reason. Bấm "Hủy" nếu bấm nhầm.',
      notificationButtons: const [
        NotificationButton(id: cancelButtonId, text: 'Hủy'),
      ],
    );
  }

  @override
  void onNotificationButtonPressed(String id) {
    if (id != cancelButtonId) return;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _detector.reset();
    // Hủy rồi thì cho phép kích hoạt lại ngay, không phải chờ cooldown.
    _lastTriggeredAt = null;
    _showIdle('Đã hủy gửi SOS');
    FlutterForegroundTask.sendDataToMain(
      _result(success: true, message: 'Đã hủy gửi SOS'),
    );
  }

  Future<void> _sendSos() async {
    _sending = true;
    FlutterForegroundTask.updateService(
      notificationTitle: 'Đang gửi SOS...',
      notificationText: 'Đang lấy vị trí và gửi lên server',
      notificationButtons: const [],
    );

    final String message;
    var success = false;
    final identity = await _storage.load();
    if (identity == null) {
      message = 'Chưa có mã thiết bị, hãy mở app một lần';
    } else if (!identity.isOnline) {
      message = 'Thiết bị đang Offline, không gửi SOS';
    } else {
      final coords = await _currentLocation(identity);
      final result = await _repository.sendSosAlert(
        deviceId: identity.deviceId,
        elderlyId: identity.elderlyId,
        timestamp: DateTime.now(),
        latitude: coords.latitude,
        longitude: coords.longitude,
      );
      success = result.isRight();
      message = result.fold(
        (failure) => 'Gửi SOS thất bại: ${failure.message}',
        (_) => 'Đã gửi cảnh báo SOS',
      );
    }

    _sending = false;
    _showIdle(message);
    FlutterForegroundTask.sendDataToMain(
      _result(success: success, message: message),
    );
  }

  /// GPS mới nhất trong 8 giây; không được thì dùng vị trí cache của hệ điều
  /// hành, rồi vị trí app lưu lần trước, cuối cùng là tọa độ mặc định.
  /// Không xin quyền ở đây: service chạy nền không hiện được hộp thoại xin quyền.
  Future<({double latitude, double longitude})> _currentLocation(
    StoredDeviceIdentity identity,
  ) async {
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
      await _storage.saveLocation(position.latitude, position.longitude);
      return (latitude: position.latitude, longitude: position.longitude);
    } catch (_) {
      // Rơi xuống các nguồn dự phòng bên dưới.
    }
    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) {
        return (latitude: last.latitude, longitude: last.longitude);
      }
    } catch (_) {}
    return (
      latitude: identity.latitude ?? AppConstants.defaultLatitude,
      longitude: identity.longitude ?? AppConstants.defaultLongitude,
    );
  }

  void _showIdle(String lastResult) {
    FlutterForegroundTask.updateService(
      notificationTitle: idleTitle,
      notificationText: '$lastResult. $idleText',
      notificationButtons: const [],
    );
  }

  Map<String, Object> _result({required bool success, required String message}) {
    return {'type': 'sosResult', 'success': success, 'message': message};
  }

  /// Chạy mỗi AppConstants.batterySyncInterval: gửi pin điện thoại lên backend
  /// khi pin đổi, để app người chăm sóc vẫn thấy pin mới cả lúc app đã đóng.
  @override
  void onRepeatEvent(DateTime timestamp) {
    // ignore: discarded_futures
    _syncBattery();
  }

  Future<void> _syncBattery() async {
    if (_syncingBattery || _sending) return;
    _syncingBattery = true;
    try {
      final level = await _batteryService.getLevel();
      final identity = await _storage.load();
      if (level == null || identity == null || !identity.isOnline) return;

      // Màn hình chính cũng đồng bộ pin khi đang mở; so với giá trị đã lưu
      // để hai bên không gửi trùng.
      if (await _storage.loadLastSentBattery() == level) return;

      final result = await _repository.updateBattery(
        deviceId: identity.deviceId,
        elderlyId: identity.elderlyId,
        timestamp: DateTime.now(),
        batteryPercent: level,
      );
      if (result.isRight()) await _storage.saveLastSentBattery(level);
    } finally {
      _syncingBattery = false;
    }
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    _countdownTimer?.cancel();
    await _screenSub?.cancel();
    await _accelSub?.cancel();
  }
}
