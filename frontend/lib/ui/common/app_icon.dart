import 'package:flutter/material.dart';

import '../../theme/app_icons.dart';

/// Icon Font Awesome của SOS Care: dùng thay cho `FaIcon` trực tiếp.
///
/// `FaIcon` của gói font_awesome_flutter chỉ là một `RichText`, nên glyph rộng hẹp khác nhau và
/// bị dồn lên góc trái khi nằm trong ô có kích thước cố định (ô prefix của TextField, avatar badge,
/// ô icon 40x40...). Widget này đặt glyph vào một khung vuông [size] x [size], căn giữa (như `Icon`
/// của Material) và thu nhỏ nếu glyph rộng hơn khung, để mọi icon thẳng hàng với nhau.
class AppIcon extends StatelessWidget {
  final FaIconData icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  const AppIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final iconTheme = IconTheme.of(context);
    final s = size ?? iconTheme.size ?? 24;
    return SizedBox.square(
      dimension: s,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: FaIcon(
          icon,
          size: s,
          color: color ?? iconTheme.color,
          semanticLabel: semanticLabel,
        ),
      ),
    );
  }
}
