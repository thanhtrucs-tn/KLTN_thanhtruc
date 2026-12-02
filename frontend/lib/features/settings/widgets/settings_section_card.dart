import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../../ui/common/motion.dart';
import '../../../ui/cards/soft_card.dart';

/// Thẻ chứa một nhóm cài đặt (kiểu thẻ mềm), tiêu đề nhóm nằm phía trên thẻ.
class SettingsSectionCard extends StatelessWidget {
  final String? title;
  final List<Widget> children;

  const SettingsSectionCard({super.key, this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return FadeSlideIn(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
              child: Text(
                title!,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.white : AppColors.ink900,
                ),
              ),
            ),
          SoftCard(
            padding: EdgeInsets.zero,
            margin: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}
