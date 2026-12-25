import 'package:flutter/material.dart';
import '../../../core/models/facility_model.dart';
import '../../map/utils/facility_origin.dart';
import '../../map/utils/map_format.dart';
import '../../../theme/app_icons.dart';
import '../../../theme/app_colors.dart';
import '../../../ui/common/app_icon.dart';

/// Thẻ gợi ý cơ sở y tế gần nhất, hiển thị ngay dưới bản đồ sự cố.
class NearbyFacilityCard extends StatelessWidget {
  final FacilityOrigin origin;
  final List<FacilityModel> facilities;
  final bool loading;
  final String? error;
  final int radiusMeters;
  final VoidCallback onRetry;
  final VoidCallback onOpenMap;

  const NearbyFacilityCard({
    super.key,
    required this.origin,
    required this.facilities,
    required this.loading,
    required this.error,
    required this.radiusMeters,
    required this.onRetry,
    required this.onOpenMap,
  });

  @override
  Widget build(BuildContext context) {
    final radiusKm = (radiusMeters / 1000).round();
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowSoft,
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Center(
                  child: AppIcon(
                    AppIcons.hospital,
                    size: 17,
                    color: AppColors.primaryDeep,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      MapFormat.tr('mapFacilitiesTitle'),
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink900,
                      ),
                    ),
                    Text(
                      MapFormat.tr(origin.subtitleKey),
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.ink500,
                      ),
                    ),
                  ],
                ),
              ),
              if (origin.point != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    MapFormat.tr('mapFacilitiesCount', {
                      'n': '${facilities.length}',
                      'r': '$radiusKm',
                    }),
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDeep,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          if (origin.point == null)
            Text(
              MapFormat.tr('mapFacilityNoOrigin'),
              style: const TextStyle(fontSize: 13, color: AppColors.ink700),
            )
          else if (loading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      MapFormat.tr('mapFacilityLoading'),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.ink500,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (error != null)
            Row(
              children: [
                const AppIcon(
                  AppIcons.warning,
                  size: 16,
                  color: AppColors.dangerDeep,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    error!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.ink700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onRetry,
                  child: Text(MapFormat.tr('mapFacilityRetry')),
                ),
              ],
            )
          else if (facilities.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  const AppIcon(
                    AppIcons.hospital,
                    size: 16,
                    color: AppColors.ink400,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      MapFormat.tr('mapFacilityEmptyTitle'),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.ink500,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onRetry,
                    child: Text(MapFormat.tr('mapFacilityRetry')),
                  ),
                ],
              ),
            )
          else
            for (var i = 0; i < facilities.take(2).length; i++)
              Padding(
                padding: EdgeInsets.only(
                  bottom: i == facilities.take(2).length - 1 ? 0 : 6,
                ),
                child: _MiniFacilityRow(
                  facility: facilities[i],
                  nearest: i == 0,
                  onTap: onOpenMap,
                ),
              ),
          const SizedBox(height: 9),
          Material(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(9),
            child: InkWell(
              onTap: onOpenMap,
              borderRadius: BorderRadius.circular(9),
              child: SizedBox(
                height: 36,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      MapFormat.tr('mapFacilitySeeAll'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDeep,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const AppIcon(
                      AppIcons.directions,
                      size: 13,
                      color: AppColors.primaryDeep,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniFacilityRow extends StatelessWidget {
  final FacilityModel facility;
  final bool nearest;
  final VoidCallback onTap;

  const _MiniFacilityRow({
    required this.facility,
    required this.nearest,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = facility.isHospital
        ? AppColors.primaryDeep
        : AppColors.secondaryDeep;
    final tint = facility.isHospital
        ? AppColors.primarySoft
        : AppColors.secondarySoft;
    final type = MapFormat.tr(
      facility.isHospital ? 'mapFacilityHospital' : 'mapFacilityClinic',
    );

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.ink200),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: AppIcon(
                    facility.isHospital ? AppIcons.hospital : AppIcons.clinic,
                    size: 14,
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            facility.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink800,
                            ),
                          ),
                        ),
                        if (nearest) ...[
                          const SizedBox(width: 4),
                          _MiniTag(
                            text: MapFormat.tr('mapFacilitiesNearest'),
                            color: AppColors.primary,
                            textColor: AppColors.onPrimary,
                          ),
                        ] else if (facility.hasEmergency) ...[
                          const SizedBox(width: 4),
                          _MiniTag(
                            text: MapFormat.tr('mapFacilitiesEmergencyTag'),
                            color: AppColors.dangerSoft,
                            textColor: AppColors.dangerDeep,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${MapFormat.facilityDistance(facility.distanceMeters)} · '
                      '${MapFormat.facilityEta(facility.etaMinutes)} · $type',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.ink500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const AppIcon(
                AppIcons.directions,
                size: 13,
                color: AppColors.ink400,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  final String text;
  final Color color;
  final Color textColor;

  const _MiniTag({
    required this.text,
    required this.color,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 8.5,
          fontWeight: FontWeight.w700,
          color: textColor,
        ),
      ),
    );
  }
}
