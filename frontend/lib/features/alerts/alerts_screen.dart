import 'package:flutter/material.dart';
import '../../core/state/app_state.dart';
import '../../core/l10n/localization.dart';
import '../../ui/common/motion.dart';
import 'widgets/soft_alert_item.dart';
import '../../ui/layout/soft_background.dart';
import 'alert_detail_screen.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_colors.dart';
import '../../ui/common/app_icon.dart';

/// Màn hình Lịch sử: danh sách cảnh báo SOS đầy đủ có lọc.
class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  String _filter = 'Tất cả';

  final List<String> _options = [
    'Tất cả',
    'Khẩn cấp',
    'Cảnh báo',
    'Chưa xử lý',
  ];
  bool _acknowledgingAll = false;

  /// Các cảnh báo CHƯA ĐỌC lúc mở tab. Vào tab là app đánh dấu tất cả đã đọc ngay, nên cần nhớ
  /// lại tập này để vẫn làm nổi chúng trong lần xem này. Rời tab thì màn bị huỷ và tập này mất.
  final Set<String> _fresh = {};

  Future<void> _acknowledgeAll() async {
    setState(() => _acknowledgingAll = true);
    final failed = await AppState().acknowledgeAllAlerts();
    if (!mounted) return;
    setState(() => _acknowledgingAll = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          failed == 0
              ? Localization.translate('markAllAcknowledgedDone')
              : Localization.translate(
                  'markAllAcknowledgedFailed',
                ).replaceAll('{n}', '$failed'),
        ),
        backgroundColor: failed == 0 ? AppColors.successDeep : AppColors.danger,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: state,
      builder: (context, child) {
        final sorted = state.sortedAlerts;
        for (final a in sorted) {
          if (!a.read) _fresh.add(a.id);
        }
        final alerts = sorted.where((a) {
          if (_filter == 'Tất cả') return true;
          if (_filter == 'Khẩn cấp') return a.urgency == 'critical';
          if (_filter == 'Cảnh báo') return a.urgency == 'warning';
          if (_filter == 'Chưa xử lý') return !a.acknowledged;
          return true;
        }).toList();

        // Chỉ highlight alert mới nhất khi nó còn chưa xử lý.
        final topAlertId = sorted.isNotEmpty && !sorted.first.acknowledged
            ? sorted.first.id
            : null;
        final hasUnacknowledged = sorted.any((a) => !a.acknowledged);
        final canAcknowledge = hasUnacknowledged && !_acknowledgingAll;

        final accent = isDark ? AppColors.primary : AppColors.royal;
        final ink = isDark ? AppColors.white : AppColors.softInk;

        // Số lượng ở từng bộ lọc, hiện cạnh nhãn: "Khẩn cấp (3)".
        int count(String f) => sorted.where((a) {
          if (f == 'Tất cả') return true;
          if (f == 'Khẩn cấp') return a.urgency == 'critical';
          if (f == 'Cảnh báo') return a.urgency == 'warning';
          return !a.acknowledged;
        }).length;

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: SoftBackground(
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        Localization.translate('alerts'),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                    ),
                  ),
                  // Thanh lọc luôn nằm trên cùng, kể cả khi bộ lọc không có kết quả,
                  // để người dùng chuyển lại bộ lọc khác được.
                  SizedBox(
                    height: 42,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 3,
                      ),
                      itemCount: _options.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, i) {
                        final o = _options[i];
                        final on = o == _filter;
                        return InkWell(
                          borderRadius: BorderRadius.circular(99),
                          onTap: () => setState(() => _filter = o),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: on
                                  ? (isDark
                                        ? AppColors.ink700
                                        : AppColors.royalSoft)
                                  : (isDark
                                        ? AppColors.ink800
                                        : AppColors.white),
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(
                                color: on ? accent : Colors.transparent,
                                width: 1.5,
                              ),
                              boxShadow: on || isDark
                                  ? null
                                  : const [
                                      BoxShadow(
                                        color: AppColors.softShadow,
                                        blurRadius: 8,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                            ),
                            child: Text(
                              '$o (${count(o)})',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: on
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isDark
                                    ? AppColors.white
                                    : AppColors.ink900,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: state.refreshData,
                      child: alerts.isEmpty
                          // Màn rỗng cũng phải cuộn được thì mới kéo để tải lại được.
                          ? CustomScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              slivers: [
                                SliverFillRemaining(
                                  hasScrollBody: false,
                                  child: Center(
                                    child: Text(
                                      _filter == 'Chưa xử lý'
                                          ? 'Không còn cảnh báo nào chưa xử lý.'
                                          : Localization.translate('noAlerts'),
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: ink,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              // Chừa chỗ dưới cùng để nút nổi không che thẻ cuối.
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                              itemCount: alerts.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, i) {
                                final a = alerts[i];
                                // Khoá theo id + bộ lọc để đổi bộ lọc thì danh sách hiện lại lần lượt.
                                return FadeSlideIn(
                                  key: ValueKey('${a.id}-$_filter'),
                                  delay: Duration(
                                    milliseconds: 45 * (i > 8 ? 8 : i),
                                  ),
                                  child: SoftAlertItem(
                                    alert: a,
                                    isLatest: a.id == topAlertId,
                                    unread: _fresh.contains(a.id),
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            AlertDetailScreen(alert: a),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Nút luôn hiện; mờ đi khi không còn alert nào chưa xử lý.
          floatingActionButton: FloatingActionButton.extended(
            onPressed: canAcknowledge ? _acknowledgeAll : null,
            backgroundColor: canAcknowledge
                ? AppColors.royal
                : (isDark ? AppColors.ink700 : AppColors.ink200),
            foregroundColor: canAcknowledge
                ? AppColors.white
                : (isDark ? AppColors.ink400 : AppColors.ink500),
            elevation: canAcknowledge ? 4 : 0,
            icon: _acknowledgingAll
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const AppIcon(AppIcons.checkCircle, size: 20),
            label: Text(
              Localization.translate('markAllAcknowledged'),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
          ),
        );
      },
    );
  }
}
