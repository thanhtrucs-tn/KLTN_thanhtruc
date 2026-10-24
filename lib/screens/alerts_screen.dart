import 'package:flutter/material.dart';
import '../utils/app_state.dart';
import '../utils/localization.dart';
import '../widgets/sos_app_header.dart';
import '../widgets/filter_chip_bar.dart';
import '../widgets/alert_list_item.dart';
import 'alert_detail_screen.dart';
import '../utils/app_icons.dart';
import '../utils/app_colors.dart';
import '../widgets/app_icon.dart';

/// Màn hình Lịch sử: danh sách cảnh báo SOS đầy đủ có lọc.
class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  String _filter = 'Tất cả';

  final List<String> _options = ['Tất cả', 'Khẩn cấp', 'Cảnh báo', 'Chưa xử lý'];
  bool _acknowledgingAll = false;

  Future<void> _acknowledgeAll() async {
    setState(() => _acknowledgingAll = true);
    final failed = await AppState().acknowledgeAllAlerts();
    if (!mounted) return;
    setState(() => _acknowledgingAll = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(failed == 0
            ? Localization.translate('markAllAcknowledgedDone')
            : Localization.translate('markAllAcknowledgedFailed').replaceAll('{n}', '$failed')),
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
        final alerts = sorted.where((a) {
          if (_filter == 'Tất cả') return true;
          if (_filter == 'Khẩn cấp') return a.urgency == 'critical';
          if (_filter == 'Cảnh báo') return a.urgency == 'warning';
          if (_filter == 'Chưa xử lý') return !a.acknowledged;
          return true;
        }).toList();

        // Chỉ highlight alert mới nhất khi nó còn chưa xử lý.
        final topAlertId =
            sorted.isNotEmpty && !sorted.first.acknowledged ? sorted.first.id : null;
        final hasUnacknowledged = sorted.any((a) => !a.acknowledged);
        final canAcknowledge = hasUnacknowledged && !_acknowledgingAll;

        return Scaffold(
          appBar: SosAppHeader(title: Localization.translate('alerts')),
          // Thanh lọc luôn nằm trên cùng, kể cả khi bộ lọc không có kết quả,
          // để người dùng chuyển lại bộ lọc khác được.
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: FilterChipBar(
                  options: _options,
                  selected: _filter,
                  onSelected: (v) => setState(() => _filter = v),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: alerts.isEmpty
                    ? Center(
                        child: Text(
                          _filter == 'Chưa xử lý'
                              ? 'Không còn cảnh báo nào chưa xử lý.'
                              : Localization.translate('noAlerts'),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      )
                    : ListView(
                        // Chừa chỗ dưới cùng để nút nổi không che thẻ cuối.
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                        children: alerts
                            .map((a) => AlertListItem(
                                  alert: a,
                                  isLatest: a.id == topAlertId,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => AlertDetailScreen(alert: a)),
                                  ),
                                ))
                            .toList(),
                      ),
              ),
            ],
          ),
          // Nút luôn hiện; mờ đi khi không còn alert nào chưa xử lý.
          floatingActionButton: FloatingActionButton.extended(
            onPressed: canAcknowledge ? _acknowledgeAll : null,
            backgroundColor: canAcknowledge
                ? AppColors.primary
                : (isDark ? AppColors.ink700 : AppColors.ink200),
            foregroundColor: canAcknowledge
                ? AppColors.onPrimary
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
