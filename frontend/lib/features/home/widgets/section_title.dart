import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';

/// Tiêu đề một mục kèm đường dẫn "xem thêm" bên phải.
class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.title,
    required this.action,
    required this.onAction,
    required this.ink,
    required this.isDark,
  });
  final String title;
  final String action;
  final VoidCallback onAction;
  final Color ink;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
          ),
          GestureDetector(
            onTap: onAction,
            child: Text(
              '$action →',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.primary : AppColors.royal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
