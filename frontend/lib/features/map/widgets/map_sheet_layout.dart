import 'package:flutter/material.dart';

/// Phần bản đồ nằm dưới mép bo tròn của tấm thông tin.
const double kMapSheetOverlap = 20;

enum MapSheetSlot { map, sheet }

/// Đặt tấm thông tin ở đáy (cao theo nội dung), bản đồ lấp phần còn lại và
/// lấn xuống dưới tấm [overlap] px để thấy bản đồ sau góc bo.
/// Nhờ vậy tâm bản đồ = tâm vùng nhìn thấy, camera bám theo luôn đúng giữa.
class MapSheetLayout extends MultiChildLayoutDelegate {
  final double overlap;
  MapSheetLayout({required this.overlap});

  @override
  void performLayout(Size size) {
    final sheet = layoutChild(
      MapSheetSlot.sheet,
      BoxConstraints(
        minWidth: size.width,
        maxWidth: size.width,
        maxHeight: size.height * 0.66,
      ),
    );
    positionChild(MapSheetSlot.sheet, Offset(0, size.height - sheet.height));
    final mapHeight = (size.height - sheet.height + overlap).clamp(
      0.0,
      size.height,
    );
    layoutChild(
      MapSheetSlot.map,
      BoxConstraints.tight(Size(size.width, mapHeight)),
    );
    positionChild(MapSheetSlot.map, Offset.zero);
  }

  @override
  bool shouldRelayout(MapSheetLayout old) => old.overlap != overlap;
}
