import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'location_address_text.dart';
import '../utils/facility_origin.dart';
import '../utils/map_format.dart';
import '../../../core/models/alert_model.dart';
import '../../../core/models/elderly_model.dart';
import '../../../core/models/facility_model.dart';
import '../../../core/state/app_state.dart';
import '../../device/ringing_device_screen.dart';
import '../set_home_screen.dart';
import '../../../theme/app_icons.dart';
import '../../../theme/app_colors.dart';
import '../../../ui/common/app_icon.dart';
import 'facility_section.dart';

class MapInfoSheet extends StatelessWidget {
  final ElderlyModel elderly;
  final AlertModel? alert;
  final FacilityOrigin? facilityOrigin;
  final List<FacilityModel> facilities;
  final int facilitiesTotalCount;
  final bool facilitiesLoading;
  final String? facilitiesError;
  final int facilityRadiusMeters;
  final String facilityFilter;
  final String? selectedFacilityId;
  final ValueChanged<String> onFacilityFilter;
  final ValueChanged<FacilityModel> onFacilityTap;
  final VoidCallback onRetryFacilities;

  const MapInfoSheet({
    super.key,
    required this.elderly,
    this.alert,
    this.facilityOrigin,
    this.facilities = const [],
    this.facilitiesTotalCount = 0,
    this.facilitiesLoading = false,
    this.facilitiesError,
    this.facilityRadiusMeters = 3000,
    this.facilityFilter = 'all',
    this.selectedFacilityId,
    required this.onFacilityFilter,
    required this.onFacilityTap,
    required this.onRetryFacilities,
  });

  bool get _sos => alert != null;

  /// Cảnh báo có tọa độ thật; không có thì chỉ biết vị trí cuối cùng.
  bool get _hasIncident => alert?.hasLocation ?? false;

  LatLng? get _point {
    if (_hasIncident) return LatLng(alert!.latitude, alert!.longitude);
    return elderly.hasLocation
        ? LatLng(elderly.latitude, elderly.longitude)
        : null;
  }

  void _call(BuildContext context) {
    if (elderly.emergencyContacts.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(MapFormat.tr('mapNoContact'))));
      return;
    }
    // Giữ cùng cách gọi như các màn khác: gọi liên hệ khẩn cấp đầu tiên.
    final phone = ElderlyModel.splitContact(elderly.emergencyContacts.first).$2;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            AppIcon(AppIcons.phone, color: AppColors.primaryDeep),
            SizedBox(width: 8),
            Expanded(
              child: Text('Cuộc gọi SOS Care', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        content: Text(
          'Hệ thống đang kết nối cuộc gọi thoại khẩn cấp tới số:\n$phone',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  Future<void> _directions(BuildContext context, LatLng p) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${p.latitude},${p.longitude}',
    );
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(uri.toString())));
    }
  }

  void _callFacility(BuildContext context, FacilityModel facility) {
    if (facility.phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(MapFormat.tr('mapFacilityNoPhone'))),
      );
      return;
    }
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            AppIcon(AppIcons.phone, color: AppColors.primaryDeep),
            SizedBox(width: 8),
            Expanded(
              child: Text('Gọi cơ sở y tế', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        content: Text(
          '${facility.name}\n${facility.phone}\n\n'
          'Hệ thống đang kết nối cuộc gọi thoại tới cơ sở này.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  Future<void> _setHome(BuildContext context) async {
    final result = await SetHomeScreen.open(
      context,
      relativeName: elderly.name,
      currentLocation: elderly.hasLocation
          ? LatLng(elderly.latitude, elderly.longitude)
          : null,
    );
    if (result == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await AppState().updateElderly(
        elderly.copyWith(
          safeZoneLat: result.lat,
          safeZoneLng: result.lng,
          address: result.address.isNotEmpty ? result.address : null,
        ),
      );
      messenger.showSnackBar(
        SnackBar(content: Text(MapFormat.tr('homeSaved'))),
      );
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(MapFormat.tr('homeSaveFailed')),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.ink800 : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.ink800;
    final muted = isDark ? AppColors.ink400 : AppColors.ink500;
    final border = isDark ? Colors.white24 : AppColors.ink300;
    final point = _point;
    final offline = elderly.isOffline && !_sos;

    final String label;
    if (_hasIncident) {
      label = MapFormat.tr('mapIncidentLocation');
    } else if (offline || _sos) {
      label = MapFormat.tr('mapLastLocation');
    } else {
      label = MapFormat.tr('mapCurrentLocation');
    }

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowSoft,
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        10,
        20,
        16 + MediaQuery.of(context).padding.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.2,
                color: _sos ? AppColors.dangerDeep : muted,
              ),
            ),
            const SizedBox(height: 4),
            if (point == null)
              Text(
                MapFormat.tr('mapWaitingGps'),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              )
            else ...[
              LocationAddressText(
                lat: point.latitude,
                lng: point.longitude,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 8),
              MinuteTicker(
                builder: (_) => Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    // SOS không GPS: không biết giờ của riêng tọa độ này
                    // (lastUpdated tính cả tin trạng thái) nên không ghi giờ.
                    if (!_sos || _hasIncident)
                      _Meta(
                        icon: AppIcons.time,
                        color: muted,
                        text: offline
                            ? MapFormat.lastSeen(elderly.lastUpdated)
                            : MapFormat.updatedAgo(
                                _sos ? alert!.time : elderly.lastUpdated,
                              ),
                      ),
                    if (!_sos &&
                        elderly.accuracy != null &&
                        elderly.accuracy! > 0)
                      _Meta(
                        icon: AppIcons.myLocation,
                        color: muted,
                        text: MapFormat.accuracy(elderly.accuracy!),
                      ),
                  ],
                ),
              ),
            ],
            if (offline) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.ink900 : AppColors.ink100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppIcon(AppIcons.offline, size: 18, color: muted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        MapFormat.tr('mapOfflineNote'),
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: isDark ? Colors.white70 : AppColors.ink700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (!elderly.hasHome) ...[
              const SizedBox(height: 14),
              _NoHomeRow(onSetHome: () => _setHome(context)),
            ],
            if (_sos) ...[
              const SizedBox(height: 16),
              FacilitySection(
                origin: facilityOrigin,
                facilities: facilities,
                totalCount: facilitiesTotalCount,
                loading: facilitiesLoading,
                error: facilitiesError,
                radiusMeters: facilityRadiusMeters,
                filter: facilityFilter,
                selectedId: selectedFacilityId,
                onFilterChanged: onFacilityFilter,
                onSelected: onFacilityTap,
                onRetry: onRetryFacilities,
                onCall: (f) => _callFacility(context, f),
                onDirections: (f) =>
                    _directions(context, LatLng(f.latitude, f.longitude)),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: () => _call(context),
                      icon: const AppIcon(AppIcons.phone, size: 18),
                      label: Text(MapFormat.tr('mapCall')),
                      style: FilledButton.styleFrom(
                        backgroundColor: _sos
                            ? AppColors.dangerDeep
                            : AppColors.primary,
                        foregroundColor: _sos
                            ? Colors.white
                            : AppColors.onPrimary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                if (!_sos) ...[
                  const SizedBox(width: 8),
                  Tooltip(
                    message: elderly.isOffline
                        ? MapFormat.tr('mapRingOffline')
                        : MapFormat.tr('mapRing'),
                    child: SizedBox(
                      width: 56,
                      height: 48,
                      child: OutlinedButton(
                        onPressed: elderly.isOffline
                            ? null
                            : () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      RingingDeviceScreen(elderly: elderly),
                                ),
                              ),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          foregroundColor: textColor,
                          side: BorderSide(color: border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: AppIcon(
                          AppIcons.notifications,
                          semanticLabel: MapFormat.tr('mapRing'),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: point == null
                        ? null
                        : () => _directions(context, point),
                    icon: const AppIcon(AppIcons.directions, size: 18),
                    label: Text(
                      MapFormat.tr(
                        _sos ? 'mapDirectionsHere' : 'mapDirections',
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textColor,
                      side: BorderSide(color: border),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final FaIconData icon;
  final String text;
  final Color color;
  const _Meta({required this.icon, required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIcon(icon, size: 12, color: color),
        const SizedBox(width: 5),
        Text(text, style: TextStyle(fontSize: 13, color: color)),
      ],
    );
  }
}

class _NoHomeRow extends StatelessWidget {
  final VoidCallback onSetHome;
  const _NoHomeRow({required this.onSetHome});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppColors.ink800;
    final muted = isDark ? AppColors.ink400 : AppColors.ink500;
    const tint = AppColors.secondarySoft;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.secondary),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const AppIcon(
              AppIcons.home,
              size: 20,
              color: AppColors.primaryDeep,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  MapFormat.tr('mapNoHome'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
                Text(
                  MapFormat.tr('mapNoHomeDesc'),
                  style: TextStyle(fontSize: 12, height: 1.4, color: muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onSetHome,
            style: TextButton.styleFrom(
              backgroundColor: tint,
              foregroundColor: AppColors.primaryDeep,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: Text(MapFormat.tr('mapSetHomeNow')),
          ),
        ],
      ),
    );
  }
}
