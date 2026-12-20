import 'package:flutter/material.dart';
import '../../core/models/alert_model.dart';
import '../../theme/app_colors.dart';
import '../../core/state/app_state.dart';
import '../../core/l10n/localization.dart';
import '../../ui/common/motion.dart';
import '../relatives/widgets/relative_picker.dart';
import '../../ui/layout/soft_background.dart';
import '../alerts/alert_detail_screen.dart';
import '../onboarding/tour_keys.dart';
import 'utils/home_format.dart';
import 'widgets/home_header.dart';
import 'widgets/greeting_banner.dart';
import 'widgets/empty_relatives_card.dart';
import 'widgets/stat_row.dart';
import 'widgets/status_card.dart';
import 'widgets/quick_actions.dart';
import 'widgets/section_title.dart';
import 'widgets/location_preview.dart';
import 'widgets/recent_alerts.dart';

/// Trang chủ: tổng quan an toàn của NGƯỜI THÂN ĐANG CHỌN (đổi người thân bằng hàng ảnh
/// phía trên). Chọn ở đây thì tab Bản đồ và Sức khỏe cũng đổi theo.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _pushedAlertId;

  /// Tự động mở màn hình báo động SOS khi có cảnh báo đang hoạt động.
  /// _pushedAlertId được set NGAY TRƯỚC addPostFrameCallback để chặn các lần build()
  /// liên tiếp đăng ký callback nhiều lần.
  void _maybeShowActiveAlert(AppState state, AlertModel? activeAlert) {
    if (activeAlert == null || _pushedAlertId == activeAlert.id) return;
    _pushedAlertId = activeAlert.id;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final navigator = Navigator.of(context);
      // Chỉ push khi Navigator còn root (không bị dispose giữa lúc user logout).
      if (!navigator.mounted) return;
      final modalRoute = ModalRoute.of(context);
      final isCurrentHome =
          modalRoute is PageRoute &&
          modalRoute.settings.name != null &&
          (modalRoute.settings.name == '/' ||
              modalRoute.settings.name == '/home');
      if (!isCurrentHome) {
        // Không tự động acknowledge khi user đang ở màn hình khác;
        // alert sẽ được đẩy khi user quay lại Home.
        _pushedAlertId = null;
        return;
      }
      // Tránh push chồng nếu route /alert-detail đã có trên stack
      // (ví dụ: user back xong, alert chưa kịp clear).
      final alreadyOnAlert =
          navigator.widget.initialRoute == '/alert-detail' ||
          ModalRoute.of(context)?.settings.name == '/alert-detail';
      if (alreadyOnAlert) {
        _pushedAlertId = null;
        return;
      }
      await navigator.push(
        MaterialPageRoute(
          settings: const RouteSettings(name: '/alert-detail'),
          builder: (_) => AlertDetailScreen(alert: activeAlert),
        ),
      );
      if (!mounted) return;
      _pushedAlertId = null;
      // Đóng màn hình khẩn cấp chỉ tính là đã đọc, không tự xác nhận xử lý.
      state.dismissAlert(activeAlert.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState();
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        _maybeShowActiveAlert(state, state.activeAlert);
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final ink = isDark ? AppColors.white : AppColors.softInk;
        final muted = isDark ? AppColors.ink400 : AppColors.softInkMuted;
        final elderly = state.selectedRelative;

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: SoftBackground(
            child: SafeArea(
              bottom: false,
              child: RefreshIndicator(
                onRefresh: state.refreshData,
                child: ListView(
                  // Nội dung ngắn hơn màn hình vẫn kéo xuống được.
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    // Các khối hiện lần lượt từ trên xuống (so le 70ms) khi mở màn.
                    _in(0, HomeHeader(state: state, muted: muted)),
                    _in(
                      1,
                      GreetingBanner(
                        state: state,
                        ink: ink,
                        muted: muted,
                        isDark: isDark,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _in(
                      2,
                      const RelativePicker(alwaysShow: true, showAdd: true),
                    ),
                    if (elderly == null)
                      _in(3, EmptyRelativesCard(ink: ink, muted: muted))
                    else ...[
                      // Đổi người thân hoặc đổi trạng thái thì ba khối này mờ chéo sang nội dung mới.
                      _in(
                        3,
                        AnimatedSwitcher(
                          // Điểm chỉ của hướng dẫn người dùng mới (gắn ở đây, không gắn vào StatusCard,
                          // vì lúc chuyển người thân khối cũ và mới cùng tồn tại một lúc).
                          key: TourKeys.status,
                          duration: const Duration(milliseconds: 280),
                          child: Column(
                            key: ValueKey(
                              '${elderly.id}-${elderly.status}-${elderly.isOffline}',
                            ),
                            children: [
                              StatRow(
                                e: elderly,
                                ink: ink,
                                muted: muted,
                                isDark: isDark,
                              ),
                              StatusCard(
                                e: elderly,
                                ink: ink,
                                muted: muted,
                                isDark: isDark,
                              ),
                            ],
                          ),
                        ),
                      ),
                      _in(
                        4,
                        QuickActions(
                          state: state,
                          e: elderly,
                          ink: ink,
                          isDark: isDark,
                        ),
                      ),
                      _in(
                        5,
                        SectionTitle(
                          title: Localization.translate('homeLocation'),
                          action: Localization.translate('homeViewMap'),
                          onAction: () => state.setNavIndex(HomeTabs.map),
                          ink: ink,
                          isDark: isDark,
                        ),
                      ),
                      _in(
                        5,
                        LocationPreview(
                          e: elderly,
                          ink: ink,
                          muted: muted,
                          isDark: isDark,
                        ),
                      ),
                      _in(
                        6,
                        SectionTitle(
                          title: Localization.translate('homeRecentAlerts'),
                          action: Localization.translate('homeViewAll'),
                          onAction: () => state.setNavIndex(HomeTabs.alerts),
                          ink: ink,
                          isDark: isDark,
                        ),
                      ),
                      _in(
                        6,
                        RecentAlerts(
                          state: state,
                          e: elderly,
                          ink: ink,
                          muted: muted,
                          isDark: isDark,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Bọc một khối bằng hiệu ứng trượt lên + hiện dần, trễ theo thứ tự [i].
  Widget _in(int i, Widget child) => FadeSlideIn(
    delay: Duration(milliseconds: 70 * i),
    child: child,
  );
}
