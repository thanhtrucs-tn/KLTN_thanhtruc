import 'package:flutter/material.dart';
import 'map_markers.dart';
import '../../../core/models/elderly_model.dart';
import '../../../core/l10n/localization.dart';
import '../../../theme/app_icons.dart';
import '../../../theme/app_colors.dart';
import '../../../ui/common/app_icon.dart';

class MapTopBar extends StatelessWidget {
  final ElderlyModel elderly;
  final bool showBack;
  const MapTopBar({super.key, required this.elderly, this.showBack = true});

  (String, Color, Color) _status() {
    if (elderly.isOffline) {
      return (
        Localization.translate('statusOffline'),
        MapStatus.offline,
        AppColors.ink600,
      );
    }
    switch (elderly.status) {
      case 'critical':
        return (
          Localization.translate('statusCriticalText'),
          AppColors.danger,
          AppColors.dangerDeep,
        );
      case 'warning':
        return (
          Localization.translate('statusWarningText'),
          AppColors.warningStrong,
          AppColors.warningDeep,
        );
      default:
        return (
          Localization.translate('statusSafeText'),
          AppColors.success,
          AppColors.successDeep,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final (label, dot, text) = _status();
    return Row(
      children: [
        if (showBack) ...[
          _CircleButton(
            icon: AppIcons.back,
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 10),
        ],
        Flexible(
          child: Container(
            height: 44,
            padding: const EdgeInsets.only(left: 14, right: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.shadow,
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    elderly.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CircleButton extends StatelessWidget {
  final FaIconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  const _CircleButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 2,
        shadowColor: Colors.black38,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 44,
            height: 44,
            child: AppIcon(icon, size: 18, color: AppColors.ink800),
          ),
        ),
      ),
    );
  }
}
