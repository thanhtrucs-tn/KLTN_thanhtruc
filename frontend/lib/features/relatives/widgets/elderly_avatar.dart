import 'package:flutter/material.dart';
import '../../../core/models/elderly_model.dart';
import '../../../ui/avatar/app_avatar.dart';

/// Avatar của người cao tuổi. Ưu tiên ảnh local, rồi URL, cuối cùng là avatar mặc định chung.
class ElderlyAvatar extends StatelessWidget {
  final ElderlyModel elderly;
  final double radius;
  final VoidCallback? onTap;

  const ElderlyAvatar({
    super.key,
    required this.elderly,
    this.radius = 20,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppAvatar(
      imageUrl: elderly.avatar,
      localPath: elderly.avatarLocalPath,
      radius: radius,
      onTap: onTap,
    );
  }
}
