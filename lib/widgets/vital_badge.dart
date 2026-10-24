import 'package:flutter/material.dart';
import '../utils/app_icons.dart';
import 'app_icon.dart';

/// Badge hiển thị chỉ số sinh tồn dạng pill nhỏ.
class VitalBadge extends StatelessWidget {
  final FaIconData icon;
  final Color color;
  final String value;
  final bool isSmall;

  const VitalBadge({
    super.key,
    required this.icon,
    required this.color,
    required this.value,
    this.isSmall = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: isSmall ? 10 : 14, vertical: isSmall ? 6 : 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(icon, color: color, size: isSmall ? 14 : 18),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              value,
              overflow: TextOverflow.ellipsis,
              softWrap: false,
              style: TextStyle(
                fontSize: isSmall ? 13 : 15,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
