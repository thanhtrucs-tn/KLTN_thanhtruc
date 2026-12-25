import 'package:flutter/material.dart';
import '../core/models/alert_model.dart';
import '../core/state/app_state.dart';
import 'sos_bottom_nav.dart';
import '../features/home/home_screen.dart';
import 'relative_tab.dart';
import '../features/alerts/alert_detail_screen.dart';
import '../features/alerts/alerts_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/chat/widgets/ai_chat_fab.dart';
import '../features/onboarding/tour_controller.dart';
import '../features/onboarding/tour_overlay.dart';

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

  /// Các tab có nút trợ lý AI nổi: Trang chủ, Sức khỏe, Lịch sử.
  static const Set<int> _aiFabTabs = {0, 2, 3};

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
    // Tài khoản mới (chưa có người thân) được hướng dẫn một lần sau khi màn hình dựng xong.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      TourController.instance.maybeAutoStart();
      // Tải lại trang khi đang ở tab Lịch sử: vẫn tính là đã mở xem cảnh báo.
      if (initialPage == _alertsTab) AppState().markAllAlertsRead();
    });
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

  String? _pushedAlertId;

  /// Tự mở màn cảnh báo khẩn cấp khi có SOS. Đặt ở khung app chứ không ở Trang chủ,
  /// vì PageView hủy các tab không hiện: đang ở tab khác vẫn phải nhận được SOS.
  /// _pushedAlertId được gán trước addPostFrameCallback để các lần build liên tiếp
  /// không mở trùng một cảnh báo.
  void _maybeShowActiveAlert(AppState state, AlertModel? activeAlert) {
    if (activeAlert == null || _pushedAlertId == activeAlert.id) return;
    _pushedAlertId = activeAlert.id;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          settings: const RouteSettings(name: '/alert-detail'),
          builder: (_) => AlertDetailScreen(alert: activeAlert),
        ),
      );
      if (!mounted) return;
      // SOS khác có thể đã mở chồng lên: chỉ quên đúng cảnh báo vừa đóng.
      if (_pushedAlertId == activeAlert.id) _pushedAlertId = null;
      // Đóng màn hình khẩn cấp chỉ tính là đã đọc, không tự xác nhận xử lý.
      state.dismissAlert(activeAlert.id);
    });
  }

  void _onNavTap(int index) => AppState().setNavIndex(index);

  @override
  Widget build(BuildContext context) {
    final state = AppState();
    return AnimatedBuilder(
      animation: state,
      builder: (context, child) {
        _maybeShowActiveAlert(state, state.activeAlert);
        // Đảm bảo index hiện tại không vượt quá số tab
        int currentIndex = state.currentNavIndex;
        if (currentIndex >= _tabCount) {
          currentIndex = 0;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            state.setNavIndex(0);
          });
        }

        // Stack để lớp hướng dẫn người dùng mới phủ được cả thanh tab phía dưới.
        return Stack(
          fit: StackFit.expand,
          children: [
            Scaffold(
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
              // Nút trợ lý AI nổi góc dưới phải. Không hiện ở Bản đồ (đè nút của bản đồ)
              // và Cài đặt (đè các dòng cuối danh sách).
              floatingActionButton: _aiFabTabs.contains(currentIndex)
                  ? const AiChatFab()
                  : null,
              bottomNavigationBar: SosBottomNav(
                currentIndex: currentIndex,
                onTap: _onNavTap,
                alertBadgeCount: state.alertBadgeCount,
              ),
            ),
            const TourOverlay(),
          ],
        );
      },
    );
  }
}
