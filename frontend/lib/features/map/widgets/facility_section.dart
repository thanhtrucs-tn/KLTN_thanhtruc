import 'package:flutter/material.dart';
import '../utils/facility_origin.dart';
import '../utils/map_format.dart';
import '../../../core/models/facility_model.dart';
import '../../../theme/app_icons.dart';
import '../../../theme/app_colors.dart';
import '../../../ui/common/app_icon.dart';

class FacilitySection extends StatelessWidget {
  final FacilityOrigin? origin;
  final List<FacilityModel> facilities;
  final int totalCount;
  final bool loading;
  final String? error;
  final int radiusMeters;
  final String filter;
  final String? selectedId;
  final ValueChanged<String> onFilterChanged;
  final ValueChanged<FacilityModel> onSelected;
  final VoidCallback onRetry;
  final ValueChanged<FacilityModel> onCall;
  final ValueChanged<FacilityModel> onDirections;

  const FacilitySection({
    super.key,
    this.origin,
    required this.facilities,
    this.totalCount = 0,
    this.loading = false,
    this.error,
    required this.radiusMeters,
    required this.filter,
    this.selectedId,
    required this.onFilterChanged,
    required this.onSelected,
    required this.onRetry,
    required this.onCall,
    required this.onDirections,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppColors.ink800;
    final muted = isDark ? AppColors.ink400 : AppColors.ink500;
    final border = isDark ? Colors.white24 : AppColors.ink200;
    final soft = isDark ? AppColors.ink900 : AppColors.primarySoft;
    final radiusKm = (radiusMeters / 1000).round();
    final visible = facilities.take(5).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    MapFormat.tr('mapFacilitiesTitle'),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    MapFormat.tr(
                      origin?.subtitleKey ?? 'mapFacilitiesSubtitle',
                    ),
                    style: TextStyle(fontSize: 11.5, color: muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: soft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                MapFormat.tr('mapFacilitiesCount', {
                  'n': '$totalCount',
                  'r': '$radiusKm',
                }),
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDeep,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _FacilityChip(
              label: MapFormat.tr('mapFacilitiesAll'),
              selected: filter == 'all',
              onTap: () => onFilterChanged('all'),
            ),
            const SizedBox(width: 6),
            _FacilityChip(
              label: MapFormat.tr('mapFacilitiesEmergency'),
              selected: filter == 'emergency',
              onTap: () => onFilterChanged('emergency'),
            ),
            const SizedBox(width: 6),
            _FacilityChip(
              label: MapFormat.tr('mapFacilitiesNear'),
              selected: filter == 'near',
              onTap: () => onFilterChanged('near'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (origin != null && origin!.point == null)
          _FacilityMessage(
            icon: AppIcons.hospital,
            text: MapFormat.tr('mapFacilityNoOrigin'),
            muted: textColor,
          )
        else if (loading)
          _FacilityMessage(
            icon: null,
            text: MapFormat.tr('mapFacilityLoading'),
            muted: muted,
          )
        else if (error != null)
          _FacilityMessage(
            icon: AppIcons.warning,
            iconColor: AppColors.dangerDeep,
            text: error!,
            muted: textColor,
            action: TextButton(
              onPressed: onRetry,
              child: Text(MapFormat.tr('mapFacilityRetry')),
            ),
          )
        else if (totalCount == 0)
          _FacilityMessage(
            icon: AppIcons.hospital,
            text: MapFormat.tr('mapFacilityEmptyTitle'),
            muted: muted,
            hint: MapFormat.tr('mapFacilityEmptyDesc'),
            action: TextButton(
              onPressed: onRetry,
              child: Text(MapFormat.tr('mapFacilityRetry')),
            ),
          )
        else if (visible.isEmpty)
          _FacilityMessage(
            icon: AppIcons.hospital,
            text: MapFormat.tr('mapFacilityEmptyTitle'),
            muted: muted,
            hint: MapFormat.tr('mapFacilityEmptyDesc'),
            action: TextButton(
              onPressed: () => onFilterChanged('all'),
              child: Text(MapFormat.tr('mapFacilitiesAll')),
            ),
          )
        else
          for (var i = 0; i < visible.length; i++)
            Padding(
              padding: EdgeInsets.only(bottom: i == visible.length - 1 ? 0 : 6),
              child: _FacilityRow(
                facility: visible[i],
                nearest: filter == 'all' && i == 0,
                selected: selectedId == visible[i].id,
                border: border,
                onTap: () => onSelected(visible[i]),
                onCall: visible[i].phone.isEmpty
                    ? null
                    : () => onCall(visible[i]),
                onDirections: () => onDirections(visible[i]),
              ),
            ),
        if (!loading && error == null && visible.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            MapFormat.tr('mapFacilitySource'),
            style: TextStyle(fontSize: 9.5, color: muted),
          ),
        ],
      ],
    );
  }
}

class _FacilityChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FacilityChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: selected ? AppColors.ink900 : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AppColors.ink900
                : (isDark ? Colors.white24 : AppColors.ink300),
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: selected
                  ? Colors.white
                  : (isDark ? Colors.white70 : AppColors.ink600),
            ),
          ),
        ),
      ),
    );
  }
}

class _FacilityRow extends StatelessWidget {
  final FacilityModel facility;
  final bool nearest;
  final bool selected;
  final Color border;
  final VoidCallback onTap;
  final VoidCallback? onCall;
  final VoidCallback onDirections;

  const _FacilityRow({
    required this.facility,
    required this.nearest,
    required this.selected,
    required this.border,
    required this.onTap,
    required this.onCall,
    required this.onDirections,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppColors.ink800;
    final muted = isDark ? AppColors.ink400 : AppColors.ink500;
    final tint = facility.isHospital
        ? (isDark
              ? AppColors.primaryDeep.withValues(alpha: 0.28)
              : AppColors.primarySoft)
        : (isDark
              ? AppColors.secondaryDeep.withValues(alpha: 0.28)
              : AppColors.secondarySoft);
    final accent = facility.isHospital
        ? AppColors.primaryDeep
        : AppColors.secondaryDeep;
    final typeLabel = MapFormat.tr(
      facility.isHospital ? 'mapFacilityHospital' : 'mapFacilityClinic',
    );

    return Material(
      color: selected
          ? (isDark
                ? AppColors.ink900
                : AppColors.primarySoft.withValues(alpha: 0.55))
          : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 7, 6, 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.primary : border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Center(
                  child: AppIcon(
                    facility.isHospital ? AppIcons.hospital : AppIcons.clinic,
                    size: 16,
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
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                          ),
                        ),
                        if (nearest) ...[
                          const SizedBox(width: 4),
                          _FacilityTag(
                            text: MapFormat.tr('mapFacilitiesNearest'),
                            color: AppColors.primary,
                            textColor: AppColors.onPrimary,
                          ),
                        ] else if (facility.hasEmergency) ...[
                          const SizedBox(width: 4),
                          _FacilityTag(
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
                      '${MapFormat.facilityEta(facility.etaMinutes)} · $typeLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10.5, color: muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              if (onCall != null)
                _FacilityAction(
                  icon: AppIcons.phone,
                  tooltip: 'Gọi ${facility.name}',
                  onPressed: onCall!,
                ),
              _FacilityAction(
                icon: AppIcons.directions,
                tooltip: 'Chỉ đường tới ${facility.name}',
                primary: true,
                onPressed: onDirections,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FacilityTag extends StatelessWidget {
  final String text;
  final Color color;
  final Color textColor;

  const _FacilityTag({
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

class _FacilityAction extends StatelessWidget {
  final FaIconData icon;
  final String tooltip;
  final bool primary;
  final VoidCallback onPressed;

  const _FacilityAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.primary = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: 32,
        height: 32,
        child: Material(
          color: primary ? AppColors.primary : Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: Center(
              child: AppIcon(
                icon,
                size: 13,
                color: primary ? AppColors.onPrimary : AppColors.ink600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FacilityMessage extends StatelessWidget {
  final FaIconData? icon;
  final Color? iconColor;
  final String text;
  final String? hint;
  final Color muted;
  final Widget? action;

  const _FacilityMessage({
    this.icon,
    this.iconColor,
    required this.text,
    this.hint,
    required this.muted,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? AppColors.ink900
            : AppColors.ink50,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          if (icon == null)
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            AppIcon(icon!, size: 16, color: iconColor ?? muted),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
                if (hint != null)
                  Text(hint!, style: TextStyle(fontSize: 10.5, color: muted)),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}
