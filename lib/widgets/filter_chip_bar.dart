import 'package:flutter/material.dart';
import '../utils/app_colors.dart';

/// Dãy chip lọc ngang cho danh sách.
class FilterChipBar extends StatelessWidget {
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;

  const FilterChipBar({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: options.map((opt) {
          final isSelected = selected == opt;
          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: ChoiceChip(
              label: Text(opt),
              selected: isSelected,
              onSelected: (_) => onSelected(opt),
              selectedColor: AppColors.primary,
              checkmarkColor: AppColors.onPrimary,
              labelStyle: TextStyle(
                color: isSelected ? AppColors.onPrimary : (isDark ? AppColors.ink300 : AppColors.ink800),
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
              backgroundColor: isDark ? AppColors.ink800 : AppColors.ink100,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          );
        }).toList(),
      ),
    );
  }
}
