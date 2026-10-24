import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../models/alert_model.dart';
import '../models/elderly_model.dart';
import '../utils/app_state.dart';
import '../utils/localization.dart';
import '../widgets/big_button.dart';
import '../map/map_preview_card.dart';
import 'map_view_screen.dart';
import '../utils/app_icons.dart';
import '../utils/app_colors.dart';
import '../widgets/app_icon.dart';

/// Màn hình thông báo đẩy khẩn cấp khi xảy ra sự cố SOS
class AlertDetailScreen extends StatefulWidget {
  final AlertModel alert;

  const AlertDetailScreen({
    super.key,
    required this.alert,
  });

  @override
  State<AlertDetailScreen> createState() => _AlertDetailScreenState();
}

class _AlertDetailScreenState extends State<AlertDetailScreen> with SingleTickerProviderStateMixin {
  late AnimationController _blinkController;
  bool _soundMuted = false;

  @override
  void initState() {
    super.initState();
    // Tạo hiệu ứng nhấp nháy đỏ nền
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _blinkController.dispose();
    super.dispose();
  }

  /// Xử lý thoát màn hình: xác nhận alert + pop về home.
  /// Dùng cho cả nút X, nút "Đã xử lý" và phím Back hệ thống.
  Future<void> _confirmAndClose() async {
    final nav = Navigator.of(context);
    try {
      await AppState().acknowledgeAlert(widget.alert.id);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Xác nhận thất bại, vui lòng thử lại'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
    if (nav.mounted && nav.canPop()) {
      nav.pop();
    }
  }

  /// Gọi điện thoại khẩn cấp (Mô phỏng gọi thoại trên desktop/simulators)
  void _makeCall(String phoneNumber) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const AppIcon(AppIcons.phone, color: AppColors.primaryDeep),
            const SizedBox(width: 8),
            const Text('Cuộc gọi SOS Care'),
          ],
        ),
        content: Text('Hệ thống đang kết nối cuộc gọi thoại khẩn cấp tới số:\n$phoneNumber'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(FaIconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(icon, color: Colors.white70, size: 16),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState();
    final relative = state.relatives.where((e) => e.id == widget.alert.elderlyId).firstOrNull;
    if (relative == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Không tìm thấy người thân')),
      );
    }

    // PopScope: cho phép bấm Back hệ thống (Android/Windows desktop) để thoát.
    // Trên desktop không có nút back vật lý, nên nếu chỉ dựa vào nút "Đã xử lý"
    // ở dưới cùng thì user không thấy được khi chưa scroll.
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          // Đảm bảo acknowledge để không bị re-push ngay sau khi back
          state.acknowledgeAlert(widget.alert.id);
        }
      },
      child: Scaffold(
        body: AnimatedBuilder(
        animation: _blinkController,
        builder: (context, child) {
          // Nhấp nháy màu đỏ mờ/rực rỡ làm màu nền khẩn cấp
          final pulseColor = Color.lerp(
            AppColors.dangerDeep,
            AppColors.danger,
            _blinkController.value,
          );

          return Container(
            color: pulseColor,
            child: child,
          );
        },
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header khẩn cấp
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    const AppIcon(AppIcons.warning, color: Colors.white, size: 30),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        Localization.translate('statusCriticalText').toUpperCase(),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: AppIcon(
                        _soundMuted ? AppIcons.volumeOff : AppIcons.volumeOn,
                        color: Colors.white,
                        size: 24,
                      ),
                      onPressed: () {
                        setState(() {
                          _soundMuted = !_soundMuted;
                        });
                      },
                    ),
                    // NÚT ĐÓNG (X) — luôn hiển thị ở góc trên cùng để user
                    // có thể thoát ngay cả khi không scroll xuống thấy được nút "Đã xử lý".
                    IconButton(
                      icon: const AppIcon(AppIcons.close, color: Colors.white, size: 24),
                      tooltip: 'Đóng',
                      onPressed: _confirmAndClose,
                    ),
                  ],
                ),
              ),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Nội dung cảnh báo chính
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white30),
                        ),
                        child: Column(
                          children: [
                            const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AppIcon(AppIcons.warning, color: AppColors.butter, size: 16),
                                SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    'CẢNH BÁO SỰ CỐ KHẨN CẤP',
                                    style: TextStyle(
                                      color: AppColors.butter,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              widget.alert.message,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            const Divider(color: Colors.white24),
                            const SizedBox(height: 8),

                            // Các dòng chi tiết
                            _buildInfoRow(AppIcons.user, 'Người thân', widget.alert.elderlyName),
                            _buildInfoRow(AppIcons.time, 'Thời gian', '${widget.alert.time.hour}:${widget.alert.time.minute.toString().padLeft(2, '0')} (${widget.alert.time.day}/${widget.alert.time.month})'),
                            _buildInfoRow(AppIcons.location, 'Vị trí sự cố', '${widget.alert.latitude.toStringAsFixed(5)}, ${widget.alert.longitude.toStringAsFixed(5)}'),
                            _buildInfoRow(AppIcons.wearable, 'Thiết bị đeo', relative.wearableDevice),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Bản đồ dẫn đường khẩn cấp
                      const Row(
                        children: [
                          AppIcon(AppIcons.map, color: Colors.white, size: 14),
                          SizedBox(width: 8),
                          Text(
                            'BẢN ĐỒ CHỈ ĐƯỜNG CỨU HỘ',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      MapPreviewCard(
                        elderly: relative,
                        incident: (widget.alert.latitude == 0 && widget.alert.longitude == 0)
                            ? null
                            : LatLng(widget.alert.latitude, widget.alert.longitude),
                        incidentTime: widget.alert.time,
                        height: 260,
                        onOpen: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => MapViewScreen(elderly: relative, alert: widget.alert),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Thao tác khẩn cấp
                      Row(
                        children: [
                          // Nút gọi điện người thân
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => _makeCall(
                                // Lấy SĐT từ chuỗi "Tên: SĐT" (phần tử thứ 2 của record).
                                ElderlyModel.splitContact(relative.emergencyContacts.first).$2,
                              ),
                              icon: const AppIcon(AppIcons.phone),
                              label: const Text('Gọi người thân'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: AppColors.onPrimary,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          // Nút gọi cứu hộ / số liên hệ khác
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => _makeCall(
                                relative.emergencyContacts.length > 1
                                    ? ElderlyModel.splitContact(relative.emergencyContacts[1]).$2
                                    : '115',
                              ),
                              icon: const AppIcon(AppIcons.shareLocation),
                              label: const Text('Gọi cứu hộ (115)'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.butter,
                                foregroundColor: AppColors.onWarning,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),

              // NÚT XÁC NHẬN ĐÃ XỬ LÝ — cố định ở đáy màn hình, luôn hiển thị
              // để user không cần scroll mới thấy được.
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.25),
                  border: const Border(top: BorderSide(color: Colors.white24)),
                ),
                child: BigButton(
                  label: Localization.translate('confirmAlert'),
                  icon: AppIcons.checkCircle,
                  color: AppColors.dangerDeep,
                  fontSize: 18,
                  iconSize: 32,
                  height: 64,
                  onPressed: _confirmAndClose,
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
