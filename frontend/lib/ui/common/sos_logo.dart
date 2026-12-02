import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

/// Logo đầy đủ của SOS Care (robot + chữ SOS).
///
/// Ảnh gốc `assets/logo/sos_care_logo.png` có nền trắng nên luôn được đặt
/// trong một thẻ trắng bo góc để không lộ viền khi nền app đổi màu.
class SosLogo extends StatelessWidget {
  /// Kích thước cạnh thẻ logo.
  final double size;
  final double radius;
  final double padding;
  final bool elevated;

  const SosLogo({
    super.key,
    this.size = 32,
    this.radius = 8,
    this.padding = 1.5,
    this.elevated = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.ink200, width: 0.8),
        boxShadow: elevated
            ? const [
                BoxShadow(
                  color: AppColors.shadowSoft,
                  blurRadius: 16,
                  offset: Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius - padding),
        child: Image.asset(
          'assets/logo/sos_care_logo.png',
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          semanticLabel: 'SOS Care',
        ),
      ),
    );
  }
}
