import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/operation_result.dart';
import '../providers/device_status_notifier.dart';
import '../providers/providers.dart';
import '../widgets/device_info_card.dart';
import '../widgets/device_identity_editor.dart';
import '../widgets/function_button_grid.dart';
import '../widgets/hardware_trigger_tile.dart';
import '../widgets/online_switch_tile.dart';
import '../widgets/sos_button.dart';


class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _booted = false;

  /// Foreground service chỉ có trên Android.
  final bool _supportsHardwareTrigger = !kIsWeb && Platform.isAndroid;
  bool _hardwareTriggerOn = false;
  bool _hardwareTriggerBusy = false;

  @override
  void initState() {
    super.initState();
    if (_supportsHardwareTrigger) {
      ref.read(sosTriggerServiceProvider).init();
      FlutterForegroundTask.addTaskDataCallback(_onTaskData);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  @override
  void dispose() {
    if (_supportsHardwareTrigger) {
      FlutterForegroundTask.removeTaskDataCallback(_onTaskData);
    }
    super.dispose();
  }

  Future<void> _bootstrap() async {
    if (_booted) return;
    _booted = true;
    await ref.read(deviceStatusNotifierProvider.notifier).bootstrap();
    if (_supportsHardwareTrigger) {
      // Service có thể vẫn đang chạy từ lần mở app trước.
      final running = await ref.read(sosTriggerServiceProvider).isRunning;
      if (mounted) setState(() => _hardwareTriggerOn = running);
    }
  }

  /// Kết quả SOS do service gửi lên (xem SosTaskHandler._result).
  void _onTaskData(Object data) {
    if (data is! Map || data['type'] != 'sosResult') return;
    ref.read(deviceStatusNotifierProvider.notifier).showHardwareTriggerResult(
          success: data['success'] == true,
          message: data['message'] as String? ?? '',
        );
  }

  Future<void> _setHardwareTrigger(bool enable) async {
    final service = ref.read(sosTriggerServiceProvider);
    setState(() => _hardwareTriggerBusy = true);
    String? error;
    if (enable) {
      error = await service.start();
    } else {
      await service.stop();
    }
    final running = await service.isRunning;
    if (!mounted) return;
    setState(() {
      _hardwareTriggerBusy = false;
      _hardwareTriggerOn = running;
    });
    if (error != null) {
      ref
          .read(deviceStatusNotifierProvider.notifier)
          .showHardwareTriggerResult(success: false, message: error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(deviceStatusNotifierProvider);
    final notifier = ref.read(deviceStatusNotifierProvider.notifier);

    _listenForOperationResult(context, ref);

    return Scaffold(
      appBar: AppBar(
        title: const Text('SOS Device Simulator'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DeviceInfoCard(
                      status: status,
                      onEditIdentity: () => DeviceIdentityEditor.show(context),
                    ),
                    const SizedBox(height: 16),
                    Builder(
                      builder: (context) => _buildSosSection(context, notifier),
                    ),
                    const SizedBox(height: 16),
                    FunctionButtonGrid(
                      onFallSimulated: notifier.sendFallEvent,
                      onOfflineSimulated: notifier.simulateOffline,
                      onSendLocation: notifier.sendCurrentLocation,
                    ),
                    const SizedBox(height: 16),
                    OnlineSwitchTile(
                      isOnline: status.isOnline,
                      onChanged: notifier.setOnline,
                    ),
                    if (_supportsHardwareTrigger) ...[
                      const SizedBox(height: 12),
                      HardwareTriggerTile(
                        isEnabled: _hardwareTriggerOn,
                        isBusy: _hardwareTriggerBusy,
                        onChanged: _setHardwareTrigger,
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSosSection(BuildContext context, DeviceStatusNotifier notifier) {
    return SizedBox(
      height: 240,
      child: Center(
        child: SosButton(
          onPressed: () => _showSosConfirmation(context, notifier),
        ),
      ),
    );
  }

  void _showSosConfirmation(
    BuildContext context,
    DeviceStatusNotifier notifier,
  ) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.emergency, color: Colors.red, size: 48),
        title: const Text('Xác nhận gửi SOS'),
        content: const Text(
          'Bạn có chắc chắn muốn gửi cảnh báo khẩn cấp SOS?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              notifier.sendSosAlert();
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Gửi SOS'),
          ),
        ],
      ),
    );
  }

  void _listenForOperationResult(BuildContext context, WidgetRef ref) {
    ref.listen(
      deviceStatusNotifierProvider.select(
        (status) => status.lastOperationResult,
      ),
      (previous, next) {
        if (next == null || previous == next) return;
        final result = next;
        final message = switch (result) {
          OperationSuccess success => success.message,
          OperationFailure failure => failure.failure.message,
        };
        final color = switch (result) {
          OperationSuccess() => Colors.green,
          OperationFailure() => Colors.red,
        };
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: color,
            behavior: SnackBarBehavior.floating,
          ),
        );
      },
    );
  }
}
