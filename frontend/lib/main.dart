// Điểm khởi động của app: chuẩn bị các dịch vụ rồi chạy [MyApp] (app/app.dart).
import 'package:flutter/material.dart';
import 'app/app.dart';
import 'app/navigator_key.dart';
import 'core/state/app_state.dart';
import 'features/auth/login_screen.dart';
import 'services/api/api_client.dart';
import 'services/realtime/device_event_service.dart';
import 'services/realtime/notification_service.dart';

/// URL backend SOS Care. Mặc định `http://localhost:8081` (trên Android emulator
/// tự đổi thành `10.0.2.2`, xem [DeviceEventMapper.resolveBackendUrl]).
/// Điện thoại thật: truyền IP LAN của laptop lúc build/run, ví dụ
/// `--dart-define=API_URL=http://192.168.1.15:8081`.
const String _kSosBackendUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://localhost:8081',
);

Future<void> main() async {
  // Đảm bảo các dịch vụ Flutter đã được khởi tạo hoàn toàn trước khi chạy app
  WidgetsFlutterBinding.ensureInitialized();

  // Bản đồ vệ tinh dùng nhiều ảnh tile: nới bộ nhớ đệm ảnh (mặc định 100MB)
  // để zoom ra/vào lại không phải tải lại tile vừa xem, đỡ khựng và chớp.
  PaintingBinding.instance.imageCache
    ..maximumSize = 2000
    ..maximumSizeBytes = 300 << 20;

  // Khởi tạo thông báo nội bộ trước khi chạy UI.
  try {
    await NotificationService().initialize();
  } catch (e) {
    debugPrint('Không khởi tạo được notification service: $e');
  }

  // Cấu hình HTTP client (base URL + xử lý 401 → đăng xuất, về login).
  ApiClient.instance.configure(_kSosBackendUrl);
  // Chỉ chạy khi refresh token bị từ chối (hết hạn 30 ngày hoặc bị thu hồi).
  // Cờ _forcedLogout chặn nhiều request cùng lỗi đẩy LoginScreen nhiều lần.
  var forcedLogout = false;
  ApiClient.instance.onUnauthorized = () {
    if (forcedLogout || !AppState().isAuthenticated) {
      return; // đã ở login / đã logout
    }
    final nav = rootNavigatorKey.currentState;
    if (nav == null) return;
    forcedLogout = true;
    AppState().logout().whenComplete(() => forcedLogout = false);
    DeviceEventService().reauthenticate(null);
    nav.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  };
  // Access token vừa được làm mới: nối lại socket bằng token mới để không mất cảnh báo SOS realtime.
  ApiClient.instance.onTokenRefreshed = (token) =>
      DeviceEventService().reauthenticate(token);

  // Khởi tạo AppState singleton để kích hoạt các cài đặt lưu trữ.
  AppState();

  // Kết nối realtime tới backend SOS Care (chưa auth; sẽ re-auth sau login).
  try {
    DeviceEventService().start(_kSosBackendUrl);
  } catch (e) {
    debugPrint('Không kết nối được realtime backend: $e');
  }

  runApp(const MyApp());
}
