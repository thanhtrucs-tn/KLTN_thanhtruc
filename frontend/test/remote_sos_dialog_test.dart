import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kltn_thanhtruc/core/models/elderly_model.dart';
import 'package:kltn_thanhtruc/features/alerts/remote_sos_screen.dart';

void main() {
  final elderly = ElderlyModel(
    id: 1,
    name: 'Nguyễn Thị Lan',
    avatar: '',
    battery: 80,
    lastUpdated: DateTime.now(),
    status: 'safe',
    latitude: 10.7769,
    longitude: 106.7009,
    heartRate: 72,
    spo2: 98,
    isOffline: false,
    wearableDevice: 'SOS Watch',
    isFallen: false,
    safeZoneRadius: 100,
    safeZoneLat: 0,
    safeZoneLng: 0,
    emergencyContacts: const ['Con trai: 0901234567'],
  );

  testWidgets('dialog xác nhận không tràn ở màn hình hẹp 320px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: RemoteSosScreen(elderly: elderly)),
    );
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('XÁC NHẬN BÁO ĐỘNG'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Xác nhận báo động từ xa'), findsOneWidget);
    expect(find.text('GỬI BÁO ĐỘNG'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
