import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/l10n/localization.dart';
import '../../core/models/elderly_model.dart';
import '../../services/api/api_client.dart';
import '../../services/api/relatives_api_service.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_colors.dart';
import '../../ui/common/app_icon.dart';

/// Màn báo động từ xa: mở màn là bật còi trên thiết bị của người thân.
/// Chỉ báo "đã bật còi" khi backend gửi được lệnh; lỗi thì hiện lý do và cho thử lại.
class RingingDeviceScreen extends StatefulWidget {
  final ElderlyModel elderly;
  const RingingDeviceScreen({super.key, required this.elderly});

  @override
  State<RingingDeviceScreen> createState() => _RingingDeviceScreenState();
}

enum _SirenState { sending, ringing, failed }

class _RingingDeviceScreenState extends State<RingingDeviceScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  Timer? _timer;
  Duration _elapsed = Duration.zero;
  _SirenState _state = _SirenState.sending;
  String? _error;
  bool _stopping = false;
  bool _stopFailed = false;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _start();
  }

  Future<void> _send(bool on) =>
      RelativesApiService.instance.setSiren(widget.elderly.id, on);

  String _message(Object e) =>
      e is ApiException ? e.message : Localization.translate('sirenError');

  Future<void> _start() async {
    setState(() {
      _state = _SirenState.sending;
      _error = null;
    });
    try {
      await _send(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _state = _SirenState.failed;
        _error = _message(e);
      });
      return;
    }
    // Người dùng thoát trước khi lệnh bật tới nơi thì tắt lại ngay
    if (!mounted) {
      _send(false).ignore();
      return;
    }
    final startedAt = DateTime.now();
    _pulseCtrl.repeat(reverse: true);
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      setState(() => _elapsed = DateTime.now().difference(startedAt));
    });
    setState(() => _state = _SirenState.ringing);
  }

  /// Tắt còi rồi đóng màn. Tắt lỗi thì ở lại và báo; bấm quay lại lần nữa là thoát.
  Future<void> _stop() async {
    if (_stopping) return;
    setState(() => _stopping = true);
    try {
      await _send(false);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stopping = false;
        _stopFailed = true;
        _error = Localization.translate('sirenStopFailed');
      });
    }
  }

  bool get _canLeave => _state != _SirenState.ringing || _stopFailed;

  void _back() => _canLeave ? Navigator.of(context).pop() : _stop();

  @override
  void dispose() {
    _timer?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _canLeave,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _stop();
      },
      child: Scaffold(
        backgroundColor: AppColors.warningDeep,
        body: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    IconButton(
                      icon: const AppIcon(AppIcons.back, color: Colors.white),
                      onPressed: _back,
                    ),
                    const SizedBox(width: 8),
                    const AppIcon(
                      AppIcons.notifications,
                      color: Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      Localization.translate('sirenTitle'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
              ),

              // Nội dung chính
              Expanded(
                child: Center(
                  child: AnimatedBuilder(
                    animation: _pulseCtrl,
                    builder: (context, _) {
                      final scale = 1.0 + _pulseCtrl.value * 0.3;
                      final alpha = 0.4 - _pulseCtrl.value * 0.3;
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Vòng pulse ngoài + icon chuông nằm chồng lên giữa vòng
                          SizedBox(
                            width: 240,
                            height: 240,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Transform.scale(
                                  scale: scale,
                                  child: Container(
                                    width: 240,
                                    height: 240,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: AppColors.butter.withValues(
                                        alpha: alpha,
                                      ),
                                    ),
                                  ),
                                ),
                                const AppIcon(
                                  AppIcons.notifications,
                                  color: Colors.white,
                                  size: 96,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 32),
                          // Tên người thân
                          Text(
                            Localization.translate(switch (_state) {
                              _SirenState.sending => 'sirenSending',
                              _SirenState.ringing => 'sirenRinging',
                              _SirenState.failed => 'sirenFailed',
                            }),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.elderly.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.elderly.wearableDevice,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.7),
                              fontSize: 12,
                            ),
                          ),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(32, 16, 32, 0),
                              child: Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          const SizedBox(height: 32),
                          // Đồng hồ đếm
                          if (_state == _SirenState.ringing)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.3),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    Localization.translate('sirenElapsed'),
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 10,
                                      letterSpacing: 1.0,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _fmt(_elapsed),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 32,
                                      fontWeight: FontWeight.w900,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),

              // Nút dừng
              Padding(
                padding: const EdgeInsets.all(20),
                child: SizedBox(
                  width: double.infinity,
                  height: 70,
                  child: ElevatedButton.icon(
                    onPressed: switch (_state) {
                      _SirenState.sending => null,
                      _SirenState.ringing => _stopping ? null : _stop,
                      _SirenState.failed => _start,
                    },
                    icon: const AppIcon(AppIcons.stop, size: 28),
                    label: Text(
                      Localization.translate(
                        _state == _SirenState.failed
                            ? 'sirenRetry'
                            : 'sirenStop',
                      ),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.warningDeep,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
