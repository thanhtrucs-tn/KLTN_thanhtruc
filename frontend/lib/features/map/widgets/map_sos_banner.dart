import 'package:flutter/material.dart';
import '../utils/map_format.dart';
import '../../../core/models/alert_model.dart';
import '../../../core/models/elderly_model.dart';
import '../../../theme/app_icons.dart';
import '../../../theme/app_colors.dart';
import '../../../ui/common/app_icon.dart';

class MapSosBanner extends StatelessWidget {
  final ElderlyModel elderly;
  final AlertModel alert;
  const MapSosBanner({super.key, required this.elderly, required this.alert});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      child: Container(
        color: AppColors.dangerDeep,
        padding: EdgeInsets.fromLTRB(
          4,
          MediaQuery.of(context).padding.top + 6,
          16,
          12,
        ),
        child: Row(
          children: [
            IconButton(
              icon: const AppIcon(AppIcons.back, color: Colors.white),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    MapFormat.tr('mapSosTitle', {'name': elderly.name}),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  MinuteTicker(
                    builder: (_) => Text(
                      '${MapFormat.tr('mapSosSubtitle', {'t': MapFormat.clock(alert.time)})} · ${MapFormat.ago(alert.time)}',
                      style: const TextStyle(
                        color: AppColors.dangerSoft,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
