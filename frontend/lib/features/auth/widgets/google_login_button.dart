import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../../../services/auth/google_auth_service.dart';
import '../../../theme/app_colors.dart';
import '../../../core/l10n/localization.dart';
import 'google_web_button_stub.dart'
    if (dart.library.js_interop) 'google_web_button.dart';

/// Nút "Tiếp tục với Google". Android: nút của app, bấm thì mở hộp chọn tài khoản.
/// Web: nút do Google vẽ. Chọn xong tài khoản thì gọi [onCredential]; lỗi thì gọi [onError].
class GoogleLoginButton extends StatefulWidget {
  final bool enabled;
  final ValueChanged<GoogleCredential> onCredential;
  final VoidCallback onError;

  const GoogleLoginButton({
    super.key,
    required this.onCredential,
    required this.onError,
    this.enabled = true,
  });

  @override
  State<GoogleLoginButton> createState() => _GoogleLoginButtonState();
}

class _GoogleLoginButtonState extends State<GoogleLoginButton> {
  StreamSubscription<GoogleCredential>? _sub;
  late final Future<void> _ready = GoogleAuthService.instance
      .ensureInitialized();

  /// Web đã cấu hình thì phải dùng nút do Google vẽ; còn lại dùng nút của app.
  bool get _useWebButton => kIsWeb && GoogleAuthService.isConfigured;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (_useWebButton) {
      _ready.then((_) {
        if (!mounted) return;
        _sub = GoogleAuthService.instance.webSignIns.listen(
          widget.onCredential,
          onError: (_) => widget.onError(),
        );
      }, onError: (_) {});
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _tap() async {
    if (!GoogleAuthService.isConfigured) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(Localization.translate('authGoogleNotConfigured')),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final credential = await GoogleAuthService.instance.signIn();
      if (credential != null) widget.onCredential(credential);
    } catch (e) {
      debugPrint('Đăng nhập Google lỗi: $e');
      widget.onError();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_useWebButton) {
      return SizedBox(
        height: 48,
        child: FutureBuilder<void>(
          future: _ready,
          builder: (context, snap) =>
              snap.connectionState == ConnectionState.done && !snap.hasError
              ? Center(child: googleWebButton())
              : const SizedBox.shrink(),
        ),
      );
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 52,
      child: OutlinedButton(
        onPressed: widget.enabled && !_busy ? _tap : null,
        style: OutlinedButton.styleFrom(
          backgroundColor: isDark ? AppColors.ink800 : AppColors.white,
          side: BorderSide(
            color: isDark ? AppColors.ink600 : AppColors.ink300,
            width: 1.4,
          ),
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox.square(
              dimension: 20,
              child: CustomPaint(painter: _GooglePainter()),
            ),
            const SizedBox(width: 10),
            Text(
              Localization.translate('authGoogle'),
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.white : AppColors.ink900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chữ "G" bốn màu của Google, vẽ bằng bốn cung tròn và một thanh ngang.
class _GooglePainter extends CustomPainter {
  const _GooglePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.22;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    void arc(double from, double sweep, Color color) => canvas.drawArc(
      rect,
      from * math.pi / 180,
      sweep * math.pi / 180,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = color,
    );
    arc(-152, 107, AppColors.googleRed);
    arc(152, 56, AppColors.googleYellow);
    arc(45, 107, AppColors.googleGreen);
    arc(0, 45, AppColors.googleBlue);
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.5,
        size.height * 0.5 - stroke / 2,
        size.width * 0.5,
        stroke,
      ),
      Paint()..color = AppColors.googleBlue,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
