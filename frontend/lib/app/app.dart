import 'package:flutter/material.dart';
import '../core/state/app_state.dart';
import '../features/chat/ai_chat_screen.dart';
import '../theme/theme.dart';
import 'navigator_key.dart';
import 'session_gate.dart';

/// Gốc của ứng dụng: chọn giao diện sáng/tối, đặt navigator chung và màn hình đầu tiên.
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
          themeMode: state.settings.isDarkMode
              ? ThemeMode.dark
              : ThemeMode.light,

          home: const SessionGate(),

          // Named route để mở màn chat AI từ các màn hình khác (nút trên Trang chủ)
          routes: {'/chat': (context) => const AiChatScreen()},
        );
      },
    );
  }
}
