import 'package:flutter/material.dart';
import '../../core/models/alert_model.dart';
import '../../core/models/elderly_model.dart';
import '../../core/models/facility_model.dart';
import '../../services/api/api_client.dart';
import '../../services/api/facilities_api_service.dart';
import '../../core/state/app_state.dart';
import '../../core/l10n/localization.dart';
import '../../ui/buttons/big_button.dart';
import '../map/widgets/map_preview_card.dart';
import '../map/map_view_screen.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_colors.dart';
import '../../ui/common/app_icon.dart';
import '../map/utils/facility_origin.dart';
import 'widgets/nearby_facility_card.dart';
import 'widgets/alert_header_bar.dart';
import 'widgets/alert_summary_box.dart';
import 'widgets/emergency_actions.dart';

/// Màn hình thông báo đẩy khẩn cấp khi xảy ra sự cố SOS
class AlertDetailScreen extends StatefulWidget {
  final AlertModel alert;

  const AlertDetailScreen({super.key, required this.alert});

  @override
  State<AlertDetailScreen> createState() => _AlertDetailScreenState();
}

class _AlertDetailScreenState extends State<AlertDetailScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _blinkController;
  bool _soundMuted = false;

  List<FacilityModel> _facilities = const [];
  bool _loadingFacilities = false;
  String? _facilitiesError;
  int _facilityRadius = 3000;

  late FacilityOrigin _origin;

  FacilityOrigin _resolveOrigin() => FacilityOrigin.of(
    widget.alert,
    AppState().relatives
        .where((e) => e.id == widget.alert.elderlyId)
        .firstOrNull,
  );

  /// SOS không kèm GPS: khi có nguồn vị trí tốt hơn (người thân vừa tải xong,
  /// thiết bị vừa bắt được GPS) thì tìm lại. Chỉ xét khi đổi nguồn, để tọa độ
  /// nhích mỗi 5 giây không làm danh sách tải lại liên tục.
  void _onStateChanged() {
    if (!mounted || widget.alert.hasLocation) return;
    if (_resolveOrigin().source != _origin.source) _loadFacilities();
  }

  @override
  void initState() {
    super.initState();
    // Tạo hiệu ứng nhấp nháy đỏ nền
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..repeat(reverse: true);
    _origin = _resolveOrigin();
    _loadFacilities();
    AppState().addListener(_onStateChanged);
  }

  @override
  void didUpdateWidget(AlertDetailScreen old) {
    super.didUpdateWidget(old);
    if (old.alert.latitude != widget.alert.latitude ||
        old.alert.longitude != widget.alert.longitude) {
      _loadFacilities();
    }
  }

  /// Tải cơ sở y tế gần vị trí sự cố để hiện trong thẻ gợi ý và trên bản đồ
  /// xem trước. Bán kính 3 km, tự mở rộng 5 km nếu chưa có kết quả.
  /// SOS không có GPS thì tìm quanh điểm thay thế, xem [FacilityOrigin].
  Future<void> _loadFacilities() async {
    final origin = _resolveOrigin();
    final point = origin.point;
    setState(() {
      _origin = origin;
      _loadingFacilities = point != null;
      _facilitiesError = null;
      _facilities = const [];
    });
    if (point == null) return;
    var radius = 3000;
    try {
      var items = await FacilitiesApiService.instance.nearby(
        latitude: point.latitude,
        longitude: point.longitude,
        radius: radius,
        limit: 20,
      );
      if (items.isEmpty) {
        radius = 5000;
        items = await FacilitiesApiService.instance.nearby(
          latitude: point.latitude,
          longitude: point.longitude,
          radius: radius,
          limit: 20,
        );
      }
      // Bỏ kết quả cũ nếu trong lúc chờ đã chuyển sang nguồn vị trí khác.
      if (!mounted || _origin != origin) return;
      setState(() {
        _facilities = items;
        _facilityRadius = radius;
        _loadingFacilities = false;
      });
    } on ApiException catch (e) {
      if (!mounted || _origin != origin) return;
      setState(() {
        _facilitiesError = e.message;
        _loadingFacilities = false;
      });
    } catch (_) {
      if (!mounted || _origin != origin) return;
      setState(() {
        _facilitiesError = Localization.translate('mapFacilityError');
        _loadingFacilities = false;
      });
    }
  }

  void _openMap(BuildContext context, ElderlyModel relative) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MapViewScreen(elderly: relative, alert: widget.alert),
      ),
    );
  }

  @override
  void dispose() {
    AppState().removeListener(_onStateChanged);
    _blinkController.dispose();
    super.dispose();
  }

  /// Nút X và phím Back: chỉ đóng màn hình, cảnh báo vẫn chưa xác nhận xử lý.
  void _dismissAndClose() {
    AppState().dismissAlert(widget.alert.id);
    final nav = Navigator.of(context);
    if (nav.canPop()) nav.pop();
  }

  /// Nút "Xác nhận đã nhận cảnh báo": xác nhận xử lý alert + pop về home.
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

  @override
  Widget build(BuildContext context) {
    final state = AppState();
    final relative = state.relatives
        .where((e) => e.id == widget.alert.elderlyId)
        .firstOrNull;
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
          // Back chỉ tính là đã đọc (và gỡ khỏi màn hình đang bật để không bị bật lại).
          state.dismissAlert(widget.alert.id);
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

            return Container(color: pulseColor, child: child);
          },
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header khẩn cấp
                AlertHeaderBar(
                  soundMuted: _soundMuted,
                  onToggleSound: () =>
                      setState(() => _soundMuted = !_soundMuted),
                  onClose: _dismissAndClose,
                ),

                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Nội dung cảnh báo chính
                        AlertSummaryBox(
                          alert: widget.alert,
                          deviceCode: relative.wearableDevice,
                        ),
                        const SizedBox(height: 16),

                        // Bản đồ dẫn đường khẩn cấp
                        const Row(
                          children: [
                            AppIcon(
                              AppIcons.map,
                              color: Colors.white,
                              size: 14,
                            ),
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
                          incident:
                              _origin.source == FacilityOriginSource.incident
                              ? _origin.point
                              : null,
                          incidentTime: widget.alert.time,
                          height: 260,
                          facilities: _facilities.take(5).toList(),
                          onOpen: () => _openMap(context, relative),
                        ),
                        const SizedBox(height: 20),
                        NearbyFacilityCard(
                          origin: _origin,
                          facilities: _facilities,
                          loading: _loadingFacilities,
                          error: _facilitiesError,
                          radiusMeters: _facilityRadius,
                          onRetry: _loadFacilities,
                          onOpenMap: () => _openMap(context, relative),
                        ),
                        const SizedBox(height: 20),

                        // Thao tác khẩn cấp
                        EmergencyActions(relative: relative),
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
                    border: const Border(
                      top: BorderSide(color: Colors.white24),
                    ),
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
