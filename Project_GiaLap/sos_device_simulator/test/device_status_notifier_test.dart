import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sos_device_simulator/core/constants/app_constants.dart';
import 'package:sos_device_simulator/core/errors/failure.dart';
import 'package:sos_device_simulator/features/sos_simulator/application/services/battery_service.dart';
import 'package:sos_device_simulator/features/sos_simulator/application/services/location_service.dart';
import 'package:sos_device_simulator/features/sos_simulator/domain/entities/operation_result.dart';
import 'package:sos_device_simulator/features/sos_simulator/domain/repositories/sos_simulator_repository.dart';
import 'package:sos_device_simulator/features/sos_simulator/presentation/providers/device_status_notifier.dart';

/// Fake repository that records invocations and returns a configurable
/// result. Used to test the notifier in isolation.
class FakeRepository implements SosSimulatorRepository {
  final Either<Failure, Unit> result;
  final List<String> calls = [];

  FakeRepository({this.result = const Right(unit)});

  @override
  Future<Either<Failure, Unit>> sendSosAlert({
    required String deviceId,
    required String elderlyId,
    required DateTime timestamp,
    required double latitude,
    required double longitude,
  }) async {
    calls.add('sendSosAlert');
    return result;
  }

  @override
  Future<Either<Failure, Unit>> sendEvent({
    required String deviceId,
    required String elderlyId,
    required DateTime timestamp,
    required double latitude,
    required double longitude,
    required String type,
  }) async {
    calls.add('sendEvent:$type');
    return result;
  }

  @override
  Future<Either<Failure, Unit>> sendLocation({
    required String deviceId,
    required String elderlyId,
    required DateTime timestamp,
    required double latitude,
    required double longitude,
  }) async {
    calls.add('sendLocation');
    return result;
  }

  @override
  Future<Either<Failure, Unit>> updateBattery({
    required String deviceId,
    required String elderlyId,
    required DateTime timestamp,
    required int batteryPercent,
  }) async {
    calls.add('updateBattery:$batteryPercent');
    return result;
  }

  @override
  Future<Either<Failure, Unit>> updateStatus({
    required String deviceId,
    required String elderlyId,
    required DateTime timestamp,
    required int batteryPercent,
    required bool isOnline,
  }) async {
    calls.add('updateStatus:$isOnline');
    return result;
  }
}

class FakeLocationService implements LocationService {
  @override
  Future<({double latitude, double longitude})> getCurrentLocation() async {
    return (
      latitude: AppConstants.defaultLatitude,
      longitude: AppConstants.defaultLongitude,
    );
  }

  @override
  Future<({double latitude, double longitude})> getLastKnown() async {
    return (
      latitude: AppConstants.defaultLatitude,
      longitude: AppConstants.defaultLongitude,
    );
  }

  @override
  void warmUp() {
    // No-op in tests.
  }
}

/// Pin giả: test điều khiển mức pin và sự kiện cắm / rút sạc.
class FakeBatteryService implements BatteryService {
  int? level;
  final stateChanges = StreamController<void>.broadcast();

  FakeBatteryService(this.level);

  @override
  Future<int?> getLevel() async => level;

  @override
  Stream<void> get onStateChanged => stateChanges.stream;
}

void main() {
  // Notifier lưu mã thiết bị / trạng thái Online qua SharedPreferences
  // (DeviceIdentityStorage), nên test cần binding + bộ nhớ giả.
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  late FakeRepository repository;
  late FakeLocationService locationService;
  late FakeBatteryService battery;
  late DeviceStatusNotifier notifier;

  setUp(() {
    repository = FakeRepository();
    locationService = FakeLocationService();
    battery = FakeBatteryService(80);
    SharedPreferences.setMockInitialValues({});
    notifier = DeviceStatusNotifier(
      repository: repository,
      locationService: locationService,
      batteryService: battery,
      batterySyncInterval: const Duration(milliseconds: 100),
    );
  });

  tearDown(() {
    notifier.dispose();
  });

  test('bootstrap reads the real phone battery and reports it', () async {
    await notifier.bootstrap();

    expect(notifier.state.batteryPercent, 80);
    expect(repository.calls, contains('updateStatus:true'));
  });

  test('battery change on the phone is sent to the backend', () async {
    await notifier.bootstrap();
    repository.calls.clear();

    battery.level = 79;
    await Future.delayed(const Duration(milliseconds: 250));

    expect(notifier.state.batteryPercent, 79);
    expect(repository.calls, contains('updateBattery:79'));
  });

  test('unchanged battery level is not sent again', () async {
    await notifier.bootstrap();
    repository.calls.clear();

    await Future.delayed(const Duration(milliseconds: 350));

    expect(repository.calls.where((c) => c.startsWith('updateBattery')), isEmpty);
  });

  test('plugging in the charger reads the battery immediately', () async {
    await notifier.bootstrap();
    repository.calls.clear();

    battery.level = 81;
    battery.stateChanges.add(null);
    await Future.delayed(const Duration(milliseconds: 30));

    expect(repository.calls, contains('updateBattery:81'));
  });

  test('battery is shown but not sent while offline', () async {
    await notifier.bootstrap();
    notifier.setOnline(false);
    await Future.delayed(const Duration(milliseconds: 30));
    repository.calls.clear();

    battery.level = 70;
    await Future.delayed(const Duration(milliseconds: 250));

    expect(notifier.state.batteryPercent, 70);
    expect(repository.calls, isNot(contains('updateBattery:70')));
  });

  test('unreadable battery keeps the last known value', () async {
    battery.level = null;
    await notifier.bootstrap();

    expect(notifier.state.batteryPercent, 100);
  });

  test('all outgoing calls are blocked when offline', () async {
    notifier.setOnline(false);
    await notifier.sendSosAlert();
    await notifier.sendFallEvent();
    await notifier.sendCurrentLocation();

    // Toggling offline reports the presence change; SOS/event/location stay blocked.
    expect(repository.calls, ['updateStatus:false']);
    expect(notifier.state.lastOperationResult, isA<OperationFailure>());
  });

  test('setOnline reports the presence change to the backend', () async {
    notifier.setOnline(true);
    expect(repository.calls, contains('updateStatus:true'));

    notifier.setOnline(false);
    expect(repository.calls, contains('updateStatus:false'));
  });
}
