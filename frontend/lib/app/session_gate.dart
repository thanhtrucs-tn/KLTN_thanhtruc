import 'package:flutter/material.dart';
import '../core/state/app_state.dart';
import '../features/auth/login_screen.dart';
import '../services/api/api_client.dart';
import '../services/auth/auth_service.dart';
import '../services/auth/token_storage.dart';
import '../services/realtime/device_event_service.dart';
import 'main_shell.dart';

/// Quyết định màn hình đầu tiên: khôi phục phiên từ token đã lưu (nếu có),
/// nếu không hợp lệ thì về màn đăng nhập.
class SessionGate extends StatefulWidget {
  const SessionGate({super.key});

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  bool _checking = true;
  bool _authenticated = false;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    var authenticated = false;
    // Có refresh token = có phiên được ghi nhớ. Access token có thể đã hết hạn,
    // ApiClient sẽ tự làm mới khi getProfile gặp 401.
    final refreshToken = await TokenStorage.getRefreshToken();

    if (refreshToken != null) {
      try {
        final profile = await AuthService.instance.getProfile();
        await AppState().restoreSession(profile);
        authenticated = true;
      } on ApiException catch (e) {
        debugPrint('Không khôi phục được phiên đăng nhập: ${e.message}');
        // 401 = refresh token bị từ chối, ApiClient đã xoá token → về màn đăng nhập.
        // Mất mạng / server lỗi (0 hoặc 5xx) thì phiên vẫn còn hiệu lực: vào app bằng
        // hồ sơ đã cache thay vì bắt đăng nhập lại.
        if (e.statusCode == 0 || e.statusCode >= 500) {
          final cached = await AuthService.instance.cachedProfile();
          if (cached != null) {
            await AppState().restoreSession(cached);
            authenticated = true;
          }
        }
      } catch (e) {
        debugPrint('Không khôi phục được phiên đăng nhập: $e');
      }
      if (authenticated) {
        DeviceEventService().reauthenticate(await TokenStorage.getToken());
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
