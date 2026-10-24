import 'package:flutter/material.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'services/api_client.dart';
import 'services/auth_service.dart';
import 'services/device_event_service.dart';
import 'services/notification_service.dart';
import 'services/token_storage.dart';
import 'utils/app_state.dart';
import 'utils/theme.dart';
import 'screens/ai_chat_screen.dart';

/// URL backend SOS Care. Mặc định `http://localhost:8081` (trên Android emulator
/// tự đổi thành `10.0.2.2`, xem [DeviceEventMapper.resolveBackendUrl]).
/// Điện thoại thật: truyền IP LAN của laptop lúc build/run, ví dụ
/// `--dart-define=API_URL=http://192.168.1.15:8081`.
const String _kSosBackendUrl =
    String.fromEnvironment('API_URL', defaultValue: 'http://localhost:8081');

/// Key điều hướng gốc — dùng để ApiClient.onUnauthorized quay về LoginScreen
/// khi JWT hết hạn (401) từ bất kỳ màn nào.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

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
  ApiClient.instance.onUnauthorized = () {
    if (!AppState().isAuthenticated) return; // đã ở login / đã logout
    final nav = rootNavigatorKey.currentState;
    if (nav == null) return;
    AppState().logout();
    DeviceEventService().reauthenticate(null);
    nav.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  };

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

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppState();

    // Dùng AnimatedBuilder lắng nghe AppState thay đổi cài đặt Sáng/Tối toàn hệ thống
    return AnimatedBuilder(
      animation: state,
      builder: (context, child) {
        return MaterialApp(
          title: 'SOS Care',
          debugShowCheckedModeBanner: false,
          navigatorKey: rootNavigatorKey,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          // Đọc cấu hình dark mode lưu trong AppState
          themeMode: state.settings.isDarkMode ? ThemeMode.dark : ThemeMode.light,

          home: const _SessionGate(),

          // Named route để mở màn chat AI từ các màn hình khác (nút trên Trang chủ)
          routes: {
            '/chat': (context) => const AiChatScreen(),
          },
        );
      },
    );
  }
}

/// Quyết định màn hình đầu tiên: khôi phục phiên từ token đã lưu (nếu có),
/// nếu không hợp lệ thì về màn đăng nhập.
class _SessionGate extends StatefulWidget {
  const _SessionGate();

  @override
  State<_SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<_SessionGate> {
  bool _checking = true;
  bool _authenticated = false;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    var authenticated = false;
    final token = await TokenStorage.getToken();

    if (token != null && token.isNotEmpty) {
      try {
        final profile = await AuthService.instance.getProfile();
        await AppState().restoreSession(profile);
        DeviceEventService().reauthenticate(token);
        authenticated = true;
      } on ApiException catch (e) {
        debugPrint('Không khôi phục được phiên đăng nhập: ${e.message}');
        if (e.statusCode == 401) await TokenStorage.clearToken();
      } catch (e) {
        debugPrint('Không khôi phục được phiên đăng nhập: $e');
      }
    }

    if (!mounted) return;
    setState(() {
      _checking = false;
      _authenticated = authenticated;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return _authenticated ? const MainShell() : const LoginScreen();
  }
}