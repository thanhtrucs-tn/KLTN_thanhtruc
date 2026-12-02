import 'package:flutter/material.dart';
import '../../../core/l10n/localization.dart';
import '../../../theme/app_icons.dart';
import '../../../theme/app_colors.dart';
import '../../../ui/common/app_icon.dart';

/// Vị trí nhà đã ghim (bắt buộc). (0, 0) nghĩa là chưa đặt.
class HomeLocationCard extends StatelessWidget {
  final double lat;
  final double lng;
  final String address;
  final VoidCallback? onPick;

  const HomeLocationCard({
    super.key,
    required this.lat,
    required this.lng,
    required this.address,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.ink800 : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.ink800;
    final accent = AppColors.primaryText(isDark);
    final hasHome = !(lat == 0 && lng == 0);

    return Card(
      elevation: 1,
      color: cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        child: Row(
          children: [
            AppIcon(AppIcons.home, color: accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    Localization.translate('homeField'),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    !hasHome
                        ? Localization.translate('mapNoHome')
                        : (address.isNotEmpty
                              ? address
                              : '${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: hasHome
                          ? textColor.withValues(alpha: 0.75)
                          : AppColors.dangerDeep,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: onPick,
              child: Text(
                Localization.translate(
                  hasHome ? 'homeChange' : 'mapSetHomeNow',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
