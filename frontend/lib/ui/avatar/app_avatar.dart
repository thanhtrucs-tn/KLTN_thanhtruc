import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// Ảnh mẫu trên mạng mà các bản app cũ tự gán cho người thân mới. Đó không phải ảnh thật
/// của người dùng nên coi như CHƯA CÓ ảnh và hiện avatar mặc định.
const String kLegacyAvatarPlaceholderUrl =
    'https://images.unsplash.com/photo-1544005313-94ddf0286df2?w=150';

/// Ảnh mẫu (người phụ nữ) mà bản cũ tự gán làm ảnh tài khoản. Cũng coi như CHƯA CÓ ảnh để
/// tài khoản đã lưu từ trước vẫn về avatar trắng mặc định.
const String kLegacyProfilePlaceholderUrl =
    'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=200';

/// Avatar mặc định duy nhất của toàn app: nền xám nhạt, hình người trắng tối giản
/// (đầu tròn + thân bán nguyệt). Vẽ bằng code nên nét ở mọi kích thước.
class DefaultAvatar extends StatelessWidget {
  /// Bán kính (đường kính = 2 * radius), cùng quy ước với [CircleAvatar].
  final double radius;

  const DefaultAvatar({super.key, this.radius = 24});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Ảnh đại diện mặc định',
      image: true,
      child: SizedBox.square(
        dimension: radius * 2,
        child: const CustomPaint(painter: _DefaultAvatarPainter()),
      ),
    );
  }
}

class _DefaultAvatarPainter extends CustomPainter {
  const _DefaultAvatarPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final circle = Rect.fromLTWH(0, 0, s, s);

    // Nền tròn
    canvas.drawCircle(
      circle.center,
      s / 2,
      Paint()..color = AppColors.avatarBackground,
    );

    // Hình người: cắt theo hình tròn để phần thân bị cắt gọn ở mép
    canvas.save();
    canvas.clipPath(Path()..addOval(circle));
    final figure = Paint()..color = AppColors.avatarFigure;
    // Đầu
    canvas.drawCircle(Offset(s * 0.5, s * 0.38), s * 0.17, figure);
    // Thân (bán nguyệt: nửa trên của hình elip, phần dưới bị clip)
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(s * 0.5, s * 0.92),
        width: s * 0.62,
        height: s * 0.52,
      ),
      figure,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Avatar tròn dùng chung cho mọi nơi (người thân, tài khoản, liên hệ...).
///
/// Thứ tự: ảnh chọn từ máy ([localPath]) → ảnh trên mạng ([imageUrl]) → [DefaultAvatar].
/// Chưa có ảnh, đường dẫn sai, ảnh đang tải hoặc tải lỗi đều hiện avatar mặc định;
/// ảnh hợp lệ không bao giờ bị thay bằng avatar mặc định.
class AppAvatar extends StatelessWidget {
  final String? imageUrl;
  final String? localPath;
  final double radius;
  final VoidCallback? onTap;

  const AppAvatar({
    super.key,
    this.imageUrl,
    this.localPath,
    this.radius = 24,
    this.onTap,
  });

  /// URL hiển thị được: http(s) hợp lệ và không phải ảnh mẫu cũ.
  static bool isUsableUrl(String? url) {
    if (url == null ||
        url.isEmpty ||
        url == kLegacyAvatarPlaceholderUrl ||
        url == kLegacyProfilePlaceholderUrl) {
      return false;
    }
    final uri = Uri.tryParse(url);
    return uri != null &&
        uri.hasAuthority &&
        (uri.scheme == 'http' || uri.scheme == 'https');
  }

  @override
  Widget build(BuildContext context) {
    final fallback = DefaultAvatar(radius: radius);
    final size = radius * 2;
    Widget child = fallback;

    final path = localPath;
    if (kIsWeb && path != null && path.isNotEmpty) {
      // Web không có hệ thống file: image_picker trả về địa chỉ blob: của trình duyệt
      child = Image.network(
        path,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      );
    } else if (!kIsWeb &&
        path != null &&
        path.isNotEmpty &&
        File(path).existsSync()) {
      child = Image.file(
        File(path),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      );
    } else if (isUsableUrl(imageUrl)) {
      child = Image.network(
        imageUrl!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, error, _) {
          // Ghi rõ URL và lý do để biết vì sao ảnh không hiện (sai host, 404, chặn CORS...)
          debugPrint('Không tải được avatar $imageUrl: $error');
          return fallback;
        },
        loadingBuilder: (_, image, progress) =>
            progress == null ? image : fallback,
      );
    }

    final avatar = ClipOval(
      child: SizedBox.square(dimension: size, child: child),
    );
    if (onTap == null) return avatar;
    return GestureDetector(onTap: onTap, child: avatar);
  }
}
