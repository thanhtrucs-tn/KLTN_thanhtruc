import 'package:flutter/material.dart';
import 'app_avatar.dart';

/// Avatar của tài khoản/người thân từ `avatarLocalPath` (ưu tiên) hoặc `avatarUrl`.
/// Thiếu ảnh hoặc ảnh lỗi thì hiện avatar mặc định chung (xem [AppAvatar]).
class ProfileAvatar extends StatelessWidget {
  final String avatarUrl;
  final String avatarLocalPath;
  final double radius;

  const ProfileAvatar({
    super.key,
    required this.avatarUrl,
    required this.avatarLocalPath,
    this.radius = 24,
  });

  @override
  Widget build(BuildContext context) {
    return AppAvatar(
      imageUrl: avatarUrl,
      localPath: avatarLocalPath,
      radius: radius,
    );
  }
}
