import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

/// Nền gradient xanh nhạt dùng chung cho các màn theo giao diện "mềm".
/// Ở chế độ tối vẽ nền tối đặc: các màn dùng nó đặt Scaffold trong suốt, nên không vẽ nền thì
/// màn được mở đè lên sẽ lộ nền trắng.
class SoftBackground extends StatelessWidget {
  final Widget child;
  const SoftBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) return ColoredBox(color: AppColors.ink900, child: child);
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.softBgTop, AppColors.softBgBottom],
        ),
      ),
      child: child,
    );
  }
}
