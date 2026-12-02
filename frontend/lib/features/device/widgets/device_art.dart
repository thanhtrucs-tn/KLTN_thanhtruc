import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';

/// Hình thiết bị vẽ bằng code: thân xanh, mặt sáng, nút tròn giữa.
class DeviceArt extends StatelessWidget {
  final double height;
  const DeviceArt({super.key, this.height = 96});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final body = isDark ? AppColors.primary : AppColors.royal;
    return Container(
      width: height * 0.62,
      height: height,
      padding: EdgeInsets.all(height * 0.07),
      decoration: BoxDecoration(
        color: body,
        borderRadius: BorderRadius.circular(height * 0.2),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.royalSoft,
          borderRadius: BorderRadius.circular(height * 0.15),
        ),
        child: Center(
          child: Container(
            width: height * 0.3,
            height: height * 0.3,
            decoration: const BoxDecoration(
              color: AppColors.white,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Container(
                width: height * 0.15,
                height: height * 0.15,
                decoration: BoxDecoration(color: body, shape: BoxShape.circle),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
