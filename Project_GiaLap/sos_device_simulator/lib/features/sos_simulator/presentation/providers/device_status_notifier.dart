import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/services/device_identity_storage.dart';
import '../../application/services/battery_service.dart';
import '../../application/services/location_service.dart';
import '../../domain/entities/device_status.dart';
import '../../domain/entities/operation_result.dart';
import '../../domain/repositories/sos_simulator_repository.dart';

/// GPS updates, and phone-battery sync. All backend operations
/// are reflected in [DeviceStatus.lastOperationResult] so the UI can show
/// Snackbar feedback. A monotonic request id guards against stale results
/// when operations overlap.
class DeviceStatusNotifier extends StateNotifier<DeviceStatus> {
  final SosSimulatorRepository _repository;
  final LocationService _locationService;
  final DeviceIdentityStorage _storage;
  final BatteryService _batteryService;
  final Duration _batterySyncInterval;

  Timer? _batteryTimer;
  StreamSubscription<void>? _batteryStateSub;
  bool _syncingBattery = false;

  int _requestId = 0;

  DeviceStatusNotifier({
    required SosSimulatorRepository repository,
    required LocationService locationService,
    DeviceIdentityStorage? storage,
    BatteryService? batteryService,
    Duration batterySyncInterval = AppConstants.batterySyncInterval,
  })  : _repository = repository,
        _locationService = locationService,
        _storage = storage ?? DeviceIdentityStorage(),
        _batteryService = batteryService ?? BatteryService(),
        _batterySyncInterval = batterySyncInterval,
        super(
          DeviceStatus(
            deviceId: AppConstants.defaultDeviceId,
            elderlyId: AppConstants.defaultElderlyId,
            lastUpdatedAt: DateTime.now(),
          ),
        );

  @override
  void dispose() {
    _batteryTimer?.cancel();
    _batteryStateSub?.cancel();
    super.dispose();
  }

  void setOnline(bool isOnline) {
    state = state.copyWith(
      isOnline: isOnline,
      lastUpdatedAt: DateTime.now(),
      lastOperationResult: isOnline
          ? const OperationSuccess('Thiết bị đã Online')
          : const OperationSuccess('Thiết bị đã Offline'),
    );
    // ignore: discarded_futures
    _storage.saveOnline(isOnline);
    _reportPresence(isOnline);
  }

  /// [lastOperationResult]. Unlike [_sendIfOnline], this is invoked after the
  /// local state flip so it always reports the new value.
  void _reportPresence(bool isOnline) {
    // ignore: discarded_futures
    () async {
      final requestId = ++_requestId;
      final result = await _repository.updateStatus(
        deviceId: state.deviceId,
        elderlyId: state.elderlyId,
        timestamp: DateTime.now(),
        batteryPercent: state.batteryPercent,
        isOnline: isOnline,
      );
      if (requestId != _requestId || !mounted) return;
      result.fold(
        (failure) => state = state.copyWith(
          lastOperationResult: OperationFailure(failure),
        ),
        (_) {},
      );
    }();
  }


  static bool isValidDeviceCode(String code) =>
      RegExp(r'^[A-Za-z0-9_\-]{3,30}$').hasMatch(code);

  /// Update the simulated device serial. Ignored if [id] is empty/invalid; the
  /// editor dialog validates with the same regex before calling.
  void setDeviceId(String id) {
    final trimmed = id.trim();
    if (!isValidDeviceCode(trimmed)) return;
    state = state.copyWith(
      deviceId: trimmed,
      lastUpdatedAt: DateTime.now(),
      lastOperationResult: const OperationSuccess('Đã cập nhật mã thiết bị'),
    );
    _saveIdentity();
  }

  /// Update the elderly pairing key — the value the caregiver must type into
  /// the "Mã/Tên thiết bị" field when adding a relative, so the relative's
  /// deviceElderlyId links to this device's telemetry stream on the backend.
  void setElderlyId(String id) {
    final trimmed = id.trim();
    if (!isValidDeviceCode(trimmed)) return;
    state = state.copyWith(
      elderlyId: trimmed,
      lastUpdatedAt: DateTime.now(),
      lastOperationResult: const OperationSuccess('Đã cập nhật mã ghép đôi'),
    );
    _saveIdentity();
  }

  void _saveIdentity() {
    // ignore: discarded_futures
    _storage.saveIdentity(deviceId: state.deviceId, elderlyId: state.elderlyId);
  }

  /// Bắt đầu đồng bộ pin: pin điện thoại chính là pin của thiết bị giả lập.
  /// Đọc ngay một lần, sau đó đọc lại khi cắm / rút sạc và mỗi
  /// [AppConstants.batterySyncInterval]. Chỉ gửi lên backend khi mức pin đổi.
  /// Gọi nhiều lần cũng an toàn.
  Future<void> startBatterySync() async {
    _batteryTimer?.cancel();
    _batteryStateSub?.cancel();
    _batteryTimer = Timer.periodic(_batterySyncInterval, (_) => syncBattery());
    _batteryStateSub = _batteryService.onStateChanged.listen(
      (_) => syncBattery(),
      onError: (_) {},
    );
    await syncBattery();
  }

  /// Đọc pin điện thoại, cập nhật màn hình, rồi gửi backend nếu khác lần gửi
  /// thành công gần nhất. Không hiện Snackbar khi thành công (pin đổi liên tục,
  /// sẽ rất ồn); lỗi mạng vẫn báo qua [lastOperationResult].
  Future<void> syncBattery() async {
    if (_syncingBattery) return;
    _syncingBattery = true;
    try {
      final level = await _batteryService.getLevel();
      if (level == null || !mounted) return;

      if (level != state.batteryPercent) {
        state = state.copyWith(
          batteryPercent: level,
          lastUpdatedAt: DateTime.now(),
        );
      }
      // Offline thì không gửi gì lên server. Khi bật Online lại,
      // _reportPresence sẽ gửi kèm mức pin hiện tại.
      if (!state.isOnline) return;

      // Foreground service cũng gửi pin khi chạy nền; so với giá trị đã lưu
      // để hai bên không gửi trùng.
      final lastSent = await _storage.loadLastSentBattery();
      if (lastSent == level) return;

      final result = await _repository.updateBattery(
        deviceId: state.deviceId,
        elderlyId: state.elderlyId,
        timestamp: DateTime.now(),
        batteryPercent: level,
      );
      if (!mounted) return;
      await result.fold(
        (failure) async => state = state.copyWith(
          lastOperationResult: OperationFailure(failure),
        ),
        (_) => _storage.saveLastSentBattery(level),
      );
    } finally {
      _syncingBattery = false;
    }
  }

  /// Populates the cached coordinates from the last known GPS fix and
  /// kicks off a background warm-up. Safe to call multiple times.
  Future<void> bootstrap() async {
    // Khôi phục mã thiết bị / trạng thái Online đã lưu từ lần chạy trước.
    // Lần đầu cài app chưa có gì thì lưu giá trị mặc định để foreground
    // service (chạy ở isolate khác) đọc được.
    final stored = await _storage.load();
    if (stored != null) {
      state = state.copyWith(
        deviceId: stored.deviceId,
        elderlyId: stored.elderlyId,
        isOnline: stored.isOnline,
      );
    } else {
      await _storage.saveIdentity(
        deviceId: state.deviceId,
        elderlyId: state.elderlyId,
      );
      await _storage.saveOnline(state.isOnline);
    }

    final coords = await _locationService.getLastKnown();
    state = state.copyWith(
      latitude: coords.latitude,
      longitude: coords.longitude,
      lastUpdatedAt: DateTime.now(),
    );
    await _storage.saveLocation(coords.latitude, coords.longitude);
    _locationService.warmUp();

    // Lấy pin thật của điện thoại trước khi báo trạng thái, để gói tin đầu
    // tiên đã mang đúng mức pin thay vì giá trị mặc định 100%.
    final level = await _batteryService.getLevel();
    if (level != null) {
      state = state.copyWith(batteryPercent: level);
      await _storage.saveLastSentBattery(level);
    }
    // The device defaults to Online (see DeviceStatus.isOnline); report that
    // initial state so a freshly started simulator is not stuck "Offline" in
    // the caregiver app until the user manually toggles the switch.
    _reportPresence(state.isOnline);
    await startBatterySync();
  }

  Future<void> sendSosAlert() async {
    await _sendIfOnline(
      action: () => _repository.sendSosAlert(
        deviceId: state.deviceId,
        elderlyId: state.elderlyId,
        timestamp: DateTime.now(),
        latitude: state.latitude,
        longitude: state.longitude,
      ),
      success: 'Đã gửi cảnh báo SOS',
    );
    _refreshLocationInBackground();
  }

  Future<void> sendEvent(String type) async {
    await _sendIfOnline(
      action: () => _repository.sendEvent(
        deviceId: state.deviceId,
        elderlyId: state.elderlyId,
        timestamp: DateTime.now(),
        latitude: state.latitude,
        longitude: state.longitude,
        type: type,
      ),
      success: 'Đã gửi sự kiện $type',
    );
    _refreshLocationInBackground();
  }

  Future<void> sendFallEvent() async {
    await sendEvent('FALL_DETECTED');
  }

  Future<void> simulateOffline() async {
    setOnline(false);
  }

  /// Explicit "send current location" — waits for a fresh GPS fix before
  /// POSTing. Used by the dedicated location button.
  Future<void> sendCurrentLocation() async {
    final coords = await _locationService.getCurrentLocation();
    state = state.copyWith(
      latitude: coords.latitude,
      longitude: coords.longitude,
      lastUpdatedAt: DateTime.now(),
    );
    await _sendIfOnline(
      action: () => _repository.sendLocation(
        deviceId: state.deviceId,
        elderlyId: state.elderlyId,
        timestamp: DateTime.now(),
        latitude: coords.latitude,
        longitude: coords.longitude,
      ),
      success: 'Đã gửi vị trí hiện tại',
    );
  }

  /// Fire-and-forget GPS refresh. Updates cached coords in state for
  /// the next event. Errors are swallowed — GPS may legitimately be
  /// unavailable (desktop, denied permission).
  void _refreshLocationInBackground() {
    // ignore: discarded_futures
    () async {
      try {
        final coords = await _locationService.getCurrentLocation();
        if (!mounted) return;
        state = state.copyWith(
          latitude: coords.latitude,
          longitude: coords.longitude,
          lastUpdatedAt: DateTime.now(),
        );
        await _storage.saveLocation(coords.latitude, coords.longitude);
      } catch (_) {
        // Silent — cached coords are still valid for the next send.
      }
    }();
  }

  /// Hiện kết quả SOS do foreground service gửi (nhấn nguồn 3 lần / lắc máy)
  /// lên Snackbar giống các thao tác bấm nút trên màn hình.
  void showHardwareTriggerResult({
    required bool success,
    required String message,
  }) {
    state = state.copyWith(
      lastUpdatedAt: DateTime.now(),
      lastOperationResult: success
          ? OperationSuccess(message)
          : OperationFailure(NetworkFailure(message: message)),
    );
  }

  Future<void> _sendIfOnline({
    required Future<Either<Failure, Unit>> Function() action,
    required String success,
  }) async {
    if (!state.isOnline) {
      state = state.copyWith(
        lastOperationResult: const OperationFailure(
          NetworkFailure(message: 'Thiết bị đang Offline, không gửi dữ liệu'),
        ),
      );
      return;
    }

    final requestId = ++_requestId;
    final result = await action();
    if (requestId != _requestId) return;

    result.fold(
      (failure) => state = state.copyWith(
        lastOperationResult: OperationFailure(failure),
      ),
      (_) => state = state.copyWith(
        lastOperationResult: OperationSuccess(success),
      ),
    );
  }
}
