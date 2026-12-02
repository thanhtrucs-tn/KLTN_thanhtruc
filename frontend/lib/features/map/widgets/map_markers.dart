import 'package:flutter/material.dart';

import '../../../core/models/elderly_model.dart';
import '../../../core/models/facility_model.dart';
import '../../../ui/avatar/app_avatar.dart';
import '../../../theme/app_icons.dart';
import '../../../theme/app_colors.dart';
import '../../../ui/common/app_icon.dart';
import '../utils/map_format.dart';

/// Màu và nhãn trạng thái dùng chung cho bản đồ.
class MapStatus {
  MapStatus._();

  static const Color offline = AppColors.ink400;

  static Color color(ElderlyModel e, {bool sos = false}) {
    if (sos) return AppColors.danger;
    if (e.isOffline) return offline;
    switch (e.status) {
      case 'critical':
        return AppColors.danger;
      case 'warning':
        return AppColors.warningStrong;
      default:
        return AppColors.success;
    }
  }

  /// Chữ cái đầu của tên gọi (từ cuối trong tên tiếng Việt: "Nguyễn Thị Lan" → "L").
  static String initial(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    final last = parts.isEmpty ? '' : parts.last;
    return last.isEmpty ? '?' : last.characters.first.toUpperCase();
  }
}

/// Marker vị trí người thân: avatar (hoặc chữ cái đầu) trong vòng màu trạng thái,
/// có đuôi nhọn chỉ đúng vào tọa độ.
///
/// Widget cao gấp đôi phần ghim (nửa dưới để trống) để khi đặt vào [Marker] với
/// alignment mặc định (center), đầu nhọn nằm đúng trên tọa độ.
class PersonMarker extends StatelessWidget {
  final ElderlyModel elderly;
  final Color color;
  final double size;

  const PersonMarker({
    super.key,
    required this.elderly,
    required this.color,
    this.size = 48,
  });

  static const double tailHeight = 9;

  /// Kích thước cần khai báo cho [Marker].
  static Size markerSize(double size) => Size(size, (size + tailHeight) * 2);

  @override
  Widget build(BuildContext context) {
    final offline = elderly.isOffline;
    final inner = size - 6;

    // Ảnh người thân, hoặc avatar mặc định chung nếu chưa có ảnh / ảnh lỗi.
    Widget avatar = AppAvatar(
      imageUrl: elderly.avatar,
      localPath: elderly.avatarLocalPath,
      radius: inner / 2,
    );
    if (offline) {
      // Chuyển xám khi mất kết nối để không bị hiểu là vị trí đang sống.
      avatar = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          0.2126,
          0.7152,
          0.0722,
          0,
          0,
          0.2126,
          0.7152,
          0.0722,
          0,
          0,
          0.2126,
          0.7152,
          0.0722,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]),
        child: avatar,
      );
    }

    final pin = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: size,
              height: size,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
                boxShadow: const [
                  BoxShadow(
                    color: AppColors.scrim,
                    blurRadius: 8,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: avatar,
            ),
            if (offline)
              Positioned(
                right: -3,
                top: -3,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.ink600,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const AppIcon(
                    AppIcons.close,
                    size: 10,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
        CustomPaint(
          size: const Size(14, tailHeight),
          painter: _TailPainter(color),
        ),
      ],
    );

    return SizedBox(
      width: size,
      height: (size + tailHeight) * 2,
      child: Column(
        children: [
          pin,
          SizedBox(height: size + tailHeight),
        ],
      ),
    );
  }
}

class _TailPainter extends CustomPainter {
  final Color color;
  _TailPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TailPainter old) => old.color != color;
}

/// Marker nhà: ô vuông trắng có biểu tượng nhà + nhãn "Nhà". Tâm ô nằm đúng tọa độ.
class HomeMarker extends StatelessWidget {
  final String label;
  final bool showLabel;

  const HomeMarker({super.key, required this.label, this.showLabel = true});

  static const Size markerSize = Size(64, 84);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: markerSize.width,
      height: markerSize.height,
      child: Column(
        children: [
          // Chừa khoảng phía trên bằng phần nhãn bên dưới để tâm ô nằm giữa marker.
          const SizedBox(height: 26),
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(9),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.scrim,
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: const AppIcon(
              AppIcons.home,
              size: 20,
              color: AppColors.primaryDeep,
            ),
          ),
          if (showLabel) ...[
            const SizedBox(height: 3),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryDeep,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Marker bệnh viện / trạm y tế gần vị trí SOS.
///
/// Bản đầy đủ có nhãn tên bên dưới; bản compact chỉ có chấm tròn để dùng trong
/// bản đồ xem trước. Màu tách biệt với marker SOS đỏ: bệnh viện xanh dương đậm,
/// trạm y tế xanh teal.
class FacilityMarker extends StatelessWidget {
  final FacilityModel facility;
  final bool compact;
  final bool selected;
  final VoidCallback? onTap;

  const FacilityMarker({
    super.key,
    required this.facility,
    this.compact = false,
    this.selected = false,
    this.onTap,
  });

  static const Size markerSize = Size(172, 74);
  static const Size compactSize = Size(34, 34);

  Color get _color =>
      facility.isHospital ? AppColors.primaryDeep : AppColors.secondaryDeep;

  @override
  Widget build(BuildContext context) {
    final dotSize = compact ? 30.0 : 34.0;
    final dot = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: dotSize,
      height: dotSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _color,
        border: Border.all(
          color: selected ? AppColors.butter : Colors.white,
          width: selected ? 3 : 2.5,
        ),
        boxShadow: const [
          BoxShadow(
            color: AppColors.scrim,
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: AppIcon(
          facility.isHospital ? AppIcons.hospital : AppIcons.clinic,
          size: compact ? 13 : 15,
          color: Colors.white,
        ),
      ),
    );

    if (compact) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: compactSize.width,
          height: compactSize.height,
          child: Center(child: dot),
        ),
      );
    }

    final label = Container(
      constraints: const BoxConstraints(maxWidth: 168),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: selected ? AppColors.primaryDeep : AppColors.ink200,
        ),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Text(
        '${facility.name} · ${MapFormat.facilityDistance(facility.distanceMeters)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          color: AppColors.ink800,
        ),
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: markerSize.width,
        height: markerSize.height,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            // Tâm chấm nằm đúng giữa marker (y = 37) để trùng tọa độ.
            Positioned(top: 20, child: dot),
            Positioned(top: 56, child: label),
          ],
        ),
      ),
    );
  }
}
