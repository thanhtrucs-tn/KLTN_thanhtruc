import 'package:flutter/material.dart';
import '../core/state/app_state.dart';
import 'sos_bottom_nav.dart';
import '../features/home/home_screen.dart';
import 'relative_tab.dart';
import '../features/alerts/alerts_screen.dart';
import '../features/settings/settings_screen.dart';

/// Shell chứa PageView + thanh điều hướng dưới cho 5 tab chính:
/// 0 Trang chủ, 1 Bản đồ, 2 Sức khỏe, 3 Lịch sử (cảnh báo), 4 Cài đặt.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static const int _tabCount = 5;
  static const int _alertsTab = 3;

  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    // Đảm bảo chỉ số ban đầu hợp lệ cho 5 tab (0..4)
    int initialPage = AppState().currentNavIndex;
    if (initialPage >= _tabCount) {
      initialPage = 0;
      AppState().setNavIndex(0);
    }
    _pageController = PageController(initialPage: initialPage);
    _shownTab = initialPage;
    AppState().addListener(_syncTab);
  }

  int _shownTab = 0;

  /// Màn con (nút chuông, nút Giám sát vị trí ở Trang chủ...) đổi tab bằng
  /// [AppState.setNavIndex]; hàm này đưa PageView theo kịp và đánh dấu đã đọc khi vào tab Lịch sử.
  void _syncTab() {
    final index = AppState().currentNavIndex;
    if (index == _shownTab ||
        index >= _tabCount ||
        !_pageController.hasClients) {
      return;
    }
    _shownTab = index;
    if (index == _alertsTab) AppState().markAllAlertsRead();
    // jumpToPage thay cho animateToPage: các tab nằm xa nhau sẽ không lướt qua và dựng bản đồ ở tab giữa.
    _pageController.jumpToPage(index);
  }

  @override
  void dispose() {
    AppState().removeListener(_syncTab);
    _pageController.dispose();
    super.dispose();
  }

  void _onNavTap(int index) => AppState().setNavIndex(index);

  @override
  Widget build(BuildContext context) {
    final state = AppState();
    return AnimatedBuilder(
      animation: state,
      builder: (context, child) {
        // Đảm bảo index hiện tại không vượt quá số tab
        int currentIndex = state.currentNavIndex;
        if (currentIndex >= _tabCount) {
          currentIndex = 0;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            state.setNavIndex(0);
          });
        }

        return Scaffold(
          body: PageView(
            controller: _pageController,
            physics: const NeverScrollableScrollPhysics(),
            children: const [
              HomeScreen(),
              MapTab(),
              HealthTab(),
              AlertsScreen(),
              SettingsScreen(),
            ],
          ),
          bottomNavigationBar: SosBottomNav(
            currentIndex: currentIndex,
            onTap: _onNavTap,
            alertBadgeCount: state.alertBadgeCount,
          ),
        );
      },
    );
  }
}
