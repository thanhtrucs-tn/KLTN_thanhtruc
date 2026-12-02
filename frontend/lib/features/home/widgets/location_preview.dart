import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../map/widgets/location_address_text.dart';
import '../../map/utils/map_tiles.dart';
import '../../../core/models/elderly_model.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_icons.dart';
import '../../../core/state/app_state.dart';
import '../../../core/l10n/localization.dart';
import '../../../ui/common/app_icon.dart';
import '../../../ui/cards/soft_card.dart';
import '../utils/home_format.dart';

/// Bản đồ thu nhỏ và địa chỉ hiện tại, chạm để mở tab Bản đồ.
class LocationPreview extends StatelessWidget {
  const LocationPreview({
    super.key,
    required this.e,
    required this.ink,
    required this.muted,
    required this.isDark,
  });
  final ElderlyModel e;
  final Color ink;
  final Color muted;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final thumb = SizedBox(
      width: 128,
      height: 80,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: e.hasLocation
            ? IgnorePointer(
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: LatLng(e.latitude, e.longitude),
                    initialZoom: 15.5,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.none,
                    ),
                  ),
                  children: [
                    ...MapTiles.layers(),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: LatLng(e.latitude, e.longitude),
                          width: 22,
                          height: 22,
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.royal,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.white,
                                width: 3,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            : ColoredBox(
                color: isDark ? AppColors.ink700 : AppColors.ink100,
                child: Center(
                  child: AppIcon(AppIcons.location, color: muted, size: 24),
                ),
              ),
      ),
    );
    return SoftCard(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(10),
      onTap: () => AppState().setNavIndex(HomeTabs.map),
      child: Row(
        children: [
          thumb,
          const SizedBox(width: 12),
          Expanded(
            child: e.hasLocation
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LocationAddressText(
                        lat: e.latitude,
                        lng: e.longitude,
                        maxLines: 3,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: ink,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        formatAgo(e.lastUpdated),
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                    ],
                  )
                : Text(
                    Localization.translate('homeNoLocation'),
                    style: TextStyle(fontSize: 13, color: muted),
                  ),
          ),
        ],
      ),
    );
  }
}
