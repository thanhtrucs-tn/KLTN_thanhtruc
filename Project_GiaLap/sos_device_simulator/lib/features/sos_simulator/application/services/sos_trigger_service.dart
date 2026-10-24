import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';

import '../../../../core/constants/app_constants.dart';
import 'sos_task_handler.dart';

/// Bật / tắt "chế độ thiết bị": foreground service chạy [SosTaskHandler] để
/// điện thoại gửi SOS khi nhấn nút nguồn 3 lần hoặc lắc mạnh, kể cả khi đã
/// khóa màn hình. Bọc plugin lại để UI không gọi thẳng `FlutterForegroundTask`
/// (giống cách [LocationService] bọc geolocator).
///
/// Chỉ dùng trên Android.
class SosTriggerService {
  static const _serviceId = 911;

  void init() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'sos_trigger',
        channelName: 'SOS chạy nền',
        channelDescription:
            'Giữ cho điện thoại nghe nút nguồn / lắc máy để gửi SOS',
        // HIGH để thông báo đếm ngược hiện rõ trên màn hình khóa.
        channelImportance: NotificationChannelImportance.HIGH,
        priority: NotificationPriority.HIGH,
        enableVibration: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        // SOS chạy theo sự kiện cảm biến; chu kỳ này chỉ để đồng bộ pin điện
        // thoại lên backend khi app không mở (xem SosTaskHandler.onRepeatEvent).
        eventAction: ForegroundTaskEventAction.repeat(
          AppConstants.batterySyncInterval.inMilliseconds,
        ),
        allowWakeLock: true,
        // Service vẫn chạy khi người dùng vuốt tắt app khỏi đa nhiệm.
        stopWithTask: false,
      ),
    );
  }

  Future<bool> get isRunning => FlutterForegroundTask.isRunningService;

  /// Xin quyền rồi bật service. Trả về thông báo lỗi, hoặc null nếu bật được.
  Future<String?> start() async {
    // Android 13+: không có quyền thông báo thì foreground service không hiện
    // được thông báo thường trực.
    if (await FlutterForegroundTask.checkNotificationPermission() !=
        NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }

    // Android 14+: service loại "location" chỉ được bật khi app ĐÃ có quyền
    // vị trí, nếu không hệ điều hành sẽ chặn ngay lúc start.
    var location = await Geolocator.checkPermission();
    if (location == LocationPermission.denied) {
      location = await Geolocator.requestPermission();
    }
    if (location == LocationPermission.denied ||
        location == LocationPermission.deniedForever) {
      return 'Cần cấp quyền vị trí để gửi SOS kèm tọa độ';
    }

    // Tránh bị hệ điều hành tắt service khi tiết kiệm pin.
    if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
      await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    }

    if (await isRunning) return null;

    final result = await FlutterForegroundTask.startService(
      serviceId: _serviceId,
      serviceTypes: [ForegroundServiceTypes.location],
      notificationTitle: SosTaskHandler.idleTitle,
      notificationText: SosTaskHandler.idleText,
      callback: startSosTriggerTask,
    );
    return switch (result) {
      ServiceRequestSuccess() => null,
      ServiceRequestFailure(:final error) => 'Không bật được chế độ nền: $error',
    };
  }

  Future<void> stop() async {
    await FlutterForegroundTask.stopService();
  }
}
