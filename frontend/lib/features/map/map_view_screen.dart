import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'utils/facility_origin.dart';
import 'utils/map_format.dart';
import 'widgets/sos_map.dart';
import '../../core/models/alert_model.dart';
import '../../core/models/elderly_model.dart';
import '../../core/models/facility_model.dart';
import '../../services/api/api_client.dart';
import '../../services/api/facilities_api_service.dart';
import '../../core/state/app_state.dart';
import 'widgets/map_sheet_layout.dart';
import 'widgets/map_top_bar.dart';
import 'widgets/map_sos_banner.dart';
import 'widgets/map_info_sheet.dart';

/// Màn bản đồ đầy đủ của một người thân.
///
/// Truyền [alert] để mở ở chế độ SOS: đánh dấu vị trí sự cố, nối với nhà,
/// canh camera thấy cả hai điểm và gợi ý bệnh viện/trạm y tế gần nhất.
///
/// Lắng nghe [AppState] nên vị trí và trạng thái cập nhật realtime khi đang mở.
class MapViewScreen extends StatefulWidget {
  final ElderlyModel elderly;
  final AlertModel? alert;

  /// true khi màn nằm trong tab của MainShell: ẩn nút quay lại.
  final bool embedded;

  /// Hàng chọn người thân (tab Bản đồ), đặt ngay dưới thanh trên cùng.
  final Widget? topExtra;

  const MapViewScreen({
    super.key,
    required this.elderly,
    this.alert,
    this.embedded = false,
    this.topExtra,
  });

  @override
  State<MapViewScreen> createState() => _MapViewScreenState();
}

class _MapViewScreenState extends State<MapViewScreen> {
  List<FacilityModel> _facilities = const [];
  bool _loadingFacilities = false;
  String? _facilitiesError;
  int _facilityRadius = 3000;
  String _facilityFilter = 'all';
  String? _selectedFacilityId;

  /// Mở từ một cảnh báo (kể cả khi cảnh báo không kèm GPS).
  bool get _sos => widget.alert != null;

  FacilityOrigin? _origin;

  FacilityOrigin? _resolveOrigin() => _sos
      ? FacilityOrigin.of(
          widget.alert!,
          AppState().relatives.firstWhere(
            (r) => r.id == widget.elderly.id,
            orElse: () => widget.elderly,
          ),
        )
      : null;

  /// SOS không kèm GPS: tìm lại khi có nguồn vị trí tốt hơn.
  void _onStateChanged() {
    if (!mounted || !_sos || widget.alert!.hasLocation) return;
    if (_resolveOrigin()!.source != _origin?.source) _loadFacilities();
  }

  @override
  void initState() {
    super.initState();
    _loadFacilities();
    AppState().addListener(_onStateChanged);
  }

  @override
  void dispose() {
    AppState().removeListener(_onStateChanged);
    super.dispose();
  }

  @override
  void didUpdateWidget(MapViewScreen old) {
    super.didUpdateWidget(old);
    final oldAlert = old.alert;
    final newAlert = widget.alert;
    final moved =
        old.elderly.id != widget.elderly.id ||
        oldAlert?.latitude != newAlert?.latitude ||
        oldAlert?.longitude != newAlert?.longitude;
    if (moved) {
      _selectedFacilityId = null;
      _loadFacilities();
    }
  }

  /// Tải cơ sở y tế quanh vị trí sự cố. Nếu bán kính 3 km không có kết quả,
  /// tự mở rộng lên 5 km và báo bán kính thực tế trên UI.
  /// SOS không có GPS thì tìm quanh điểm thay thế, xem [FacilityOrigin].
  Future<void> _loadFacilities() async {
    final origin = _resolveOrigin();
    _origin = origin;
    final point = origin?.point;
    if (point == null) {
      if (_facilities.isNotEmpty ||
          _loadingFacilities ||
          _facilitiesError != null) {
        setState(() {
          _facilities = const [];
          _loadingFacilities = false;
          _facilitiesError = null;
          _selectedFacilityId = null;
        });
      }
      return;
    }

    setState(() {
      _loadingFacilities = true;
      _facilitiesError = null;
      _facilities = const [];
      _selectedFacilityId = null;
    });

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
        _selectedFacilityId = items.isNotEmpty ? items.first.id : null;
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
        _facilitiesError = MapFormat.tr('mapFacilityError');
        _loadingFacilities = false;
      });
    }
  }

  List<FacilityModel> get _filteredFacilities {
    switch (_facilityFilter) {
      case 'emergency':
        return _facilities.where((f) => f.hasEmergency).toList();
      case 'near':
        return _facilities.where((f) => f.distanceMeters <= 2000).toList();
      default:
        return _facilities;
    }
  }

  void _setFacilityFilter(String filter) {
    if (_facilityFilter == filter) return;
    setState(() {
      _facilityFilter = filter;
      final visible = _filteredFacilities;
      if (visible.isNotEmpty &&
          !visible.any((f) => f.id == _selectedFacilityId)) {
        _selectedFacilityId = visible.first.id;
      }
    });
  }

  void _selectFacility(FacilityModel facility) {
    setState(() => _selectedFacilityId = facility.id);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState();
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final e = state.relatives.firstWhere(
          (r) => r.id == widget.elderly.id,
          orElse: () => widget.elderly,
        );
        final incident = _sos && widget.alert!.hasLocation
            ? LatLng(widget.alert!.latitude, widget.alert!.longitude)
            : null;
        final topPad = MediaQuery.of(context).padding.top;
        final topBarBottom = _sos ? topPad + 72 : topPad + 12 + 44;
        final facilities = _filteredFacilities;

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: _sos ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
          child: Scaffold(
            body: Stack(
              children: [
                CustomMultiChildLayout(
                  delegate: MapSheetLayout(overlap: kMapSheetOverlap),
                  children: [
                    LayoutId(
                      id: MapSheetSlot.map,
                      child: SosMap(
                        elderly: e,
                        incident: incident,
                        topInset: topBarBottom + 16,
                        bottomInset: kMapSheetOverlap,
                        facilities: facilities.take(5).toList(),
                        selectedFacilityId: _selectedFacilityId,
                        onFacilityTap: _selectFacility,
                      ),
                    ),
                    LayoutId(
                      id: MapSheetSlot.sheet,
                      child: MapInfoSheet(
                        elderly: e,
                        alert: widget.alert,
                        facilityOrigin: _origin,
                        facilities: facilities,
                        facilitiesTotalCount: _facilities.length,
                        facilitiesLoading: _loadingFacilities,
                        facilitiesError: _facilitiesError,
                        facilityRadiusMeters: _facilityRadius,
                        facilityFilter: _facilityFilter,
                        selectedFacilityId: _selectedFacilityId,
                        onFacilityFilter: _setFacilityFilter,
                        onFacilityTap: _selectFacility,
                        onRetryFacilities: _loadFacilities,
                      ),
                    ),
                  ],
                ),
                if (_sos)
                  MapSosBanner(elderly: e, alert: widget.alert!)
                else
                  Positioned(
                    left: 16,
                    right: 16,
                    top: topPad + 12,
                    child: MapTopBar(elderly: e, showBack: !widget.embedded),
                  ),
                if (!_sos && widget.topExtra != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: topPad + 12 + 44 + 8,
                    child: widget.topExtra!,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
