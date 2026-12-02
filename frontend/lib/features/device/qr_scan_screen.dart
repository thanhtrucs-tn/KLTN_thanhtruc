import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_icons.dart';
import 'utils/device_qr.dart';
import '../../core/l10n/localization.dart';
import '../../ui/common/app_icon.dart';

/// Màn quét mã QR trên thiết bị đeo. Quét được mã hợp lệ thì đóng màn và trả mã về.
class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});

  /// Có camera quét được trên nền tảng này không (Android, iOS và web).
  static bool get isSupported =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  /// Mở màn quét; trả null nếu người dùng đóng mà chưa quét được.
  static Future<String?> scan(BuildContext context) => Navigator.push<String>(
    context,
    MaterialPageRoute(builder: (_) => const QrScanScreen()),
  );

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen>
    with SingleTickerProviderStateMixin {
  final MobileScannerController _camera = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  late final AnimationController _line = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);
  bool _done = false;
  bool _invalid = false;

  @override
  void dispose() {
    _line.dispose();
    _camera.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done || capture.barcodes.isEmpty) return;
    final code = parseDeviceCode(capture.barcodes.first.rawValue);
    if (code == null) {
      if (!_invalid) setState(() => _invalid = true);
      return;
    }
    _done = true; // camera có thể báo nhiều lần cho cùng một mã
    Navigator.pop(context, code);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ink900,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 8, 6),
              child: Row(
                children: [
                  IconButton(
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).backButtonTooltip,
                    onPressed: () => Navigator.pop(context),
                    icon: const AppIcon(
                      AppIcons.back,
                      size: 20,
                      color: AppColors.white,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      Localization.translate('qrTitle'),
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: AppColors.white,
                      ),
                    ),
                  ),
                  if (!kIsWeb)
                    IconButton(
                      tooltip: Localization.translate('qrTorch'),
                      onPressed: _camera.toggleTorch,
                      icon: const AppIcon(
                        AppIcons.flash,
                        size: 20,
                        color: AppColors.white,
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(
                    controller: _camera,
                    onDetect: _onDetect,
                    errorBuilder: (context, error) => _cameraError(),
                  ),
                  IgnorePointer(child: Center(child: _frame())),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
              child: Text(
                Localization.translate(_invalid ? 'qrInvalid' : 'qrHint'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.5,
                  color: _invalid ? AppColors.dangerOnDark : AppColors.white,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                Localization.translate('qrManual'),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  /// Khung ngắm vuông bo góc, có vạch quét chạy lên xuống.
  Widget _frame() {
    const side = 240.0;
    return Container(
      width: side,
      height: side,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.primary, width: 3),
      ),
      child: AnimatedBuilder(
        animation: _line,
        builder: (context, _) => Align(
          alignment: Alignment(
            0,
            MediaQuery.of(context).disableAnimations
                ? 0
                : _line.value * 1.8 - 0.9,
          ),
          child: Container(
            height: 2,
            margin: const EdgeInsets.symmetric(horizontal: 16),
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }

  Widget _cameraError() => ColoredBox(
    color: AppColors.ink900,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          Localization.translate('qrNoCamera'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.white,
            fontSize: 15,
            height: 1.5,
          ),
        ),
      ),
    ),
  );
}
