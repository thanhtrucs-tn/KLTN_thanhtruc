import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kltn_thanhtruc/core/models/alert_model.dart';
import 'package:kltn_thanhtruc/core/state/app_state.dart';
import 'package:kltn_thanhtruc/features/alerts/alert_detail_screen.dart';
import 'package:kltn_thanhtruc/features/map/map_view_screen.dart';
import 'package:kltn_thanhtruc/services/api/api_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Màn cảnh báo SOS phải có bệnh viện gần nhất ngay khi mở, kể cả khi thiết bị
/// chưa bắt được GPS (cảnh báo có tọa độ (0, 0)).
void main() {
  late List<Uri> facilityCalls;
  Map<String, dynamic>? latestLocation;
  double? homeLat, homeLng;

  http.Response ok(Object? data) => http.Response(
    json.encode({'success': true, 'data': data, 'message': 'ok'}),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  AlertModel alert({double lat = 0, double lng = 0}) => AlertModel(
    id: '1',
    elderlyId: 7,
    elderlyName: 'Bà A',
    time: DateTime.now(),
    locationName: '',
    urgency: 'critical',
    message: 'SOS khẩn cấp: Bà A',
    acknowledged: false,
    read: false,
    type: 'sos',
    latitude: lat,
    longitude: lng,
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    facilityCalls = [];
    latestLocation = null;
    homeLat = homeLng = null;
    ApiClient.instance.configure('http://localhost:8081');
    ApiClient.instance.setHttpClientForTesting(
      MockClient((req) async {
        if (req.url.path == '/api/relatives') {
          return ok([
            {
              'id': 7,
              'name': 'Bà A',
              'avatar': '',
              'safeZoneRadius': 300,
              'safeZoneLat': homeLat,
              'safeZoneLng': homeLng,
              'wearableDevice': 'SOS_BOX_01',
              'contacts': [],
              'latestLocation': latestLocation,
              'latestStatus': null,
            },
          ]);
        }
        if (req.url.path == '/api/facilities/nearby') {
          facilityCalls.add(req.url);
          return ok([
            {
              'id': 'node/1',
              'name': 'Bệnh viện Thử Nghiệm',
              'type': 'hospital',
              'hasEmergency': true,
              'latitude': 10.78,
              'longitude': 106.7,
              'distanceMeters': 500,
              'etaMinutes': 2,
            },
          ]);
        }
        return ok([]);
      }),
    );
  });

  Future<void> open(
    WidgetTester tester,
    Widget screen, {
    double width = 420,
  }) async {
    // Test chặn mạng nên ảnh nền bản đồ luôn lỗi 400: chỉ bỏ qua đúng loại này.
    final report = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exception is http.ClientException) return;
      report?.call(details);
    };
    addTearDown(() => FlutterError.onError = report);
    tester.view.physicalSize = Size(width, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(AppState().reloadRelatives);
    await tester.pumpWidget(MaterialApp(home: screen));
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  // Mỗi test dùng một tọa độ khác nhau vì FacilitiesApiService có cache 5 phút.
  testWidgets('SOS có GPS: tìm quanh vị trí sự cố', (tester) async {
    latestLocation = {'latitude': 10.11, 'longitude': 106.11};
    await open(tester, AlertDetailScreen(alert: alert(lat: 10.1, lng: 106.1)));
    expect(facilityCalls.single.queryParameters['lat'], '10.1');
    expect(find.text('Bệnh viện Thử Nghiệm'), findsOneWidget);
    expect(find.text('Tính từ vị trí sự cố'), findsOneWidget);
  });

  testWidgets('SOS không GPS: tìm quanh vị trí gần nhất đã biết', (
    tester,
  ) async {
    latestLocation = {'latitude': 10.2, 'longitude': 106.2};
    homeLat = 10.3;
    homeLng = 106.3;
    await open(tester, AlertDetailScreen(alert: alert()));
    expect(facilityCalls.single.queryParameters['lat'], '10.2');
    expect(find.text('Bệnh viện Thử Nghiệm'), findsOneWidget);
    expect(find.textContaining('vị trí cuối cùng đã biết'), findsOneWidget);
  });

  testWidgets('SOS không GPS, chưa từng có vị trí: tìm quanh nhà', (
    tester,
  ) async {
    homeLat = 10.4;
    homeLng = 106.4;
    await open(tester, AlertDetailScreen(alert: alert()));
    expect(facilityCalls.single.queryParameters['lat'], '10.4');
    expect(find.text('Bệnh viện Thử Nghiệm'), findsOneWidget);
    expect(find.textContaining('Tính từ nhà'), findsOneWidget);
  });

  testWidgets('Không có vị trí nào: báo rõ, có GPS thì tự tìm', (tester) async {
    await open(tester, AlertDetailScreen(alert: alert()));
    expect(facilityCalls, isEmpty);
    expect(find.textContaining('chưa tìm được cơ sở y tế'), findsOneWidget);

    // Thiết bị bắt được GPS khi màn cảnh báo vẫn đang mở.
    latestLocation = {'latitude': 10.5, 'longitude': 106.5};
    await tester.runAsync(AppState().reloadRelatives);
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(facilityCalls.single.queryParameters['lat'], '10.5');
    expect(find.text('Bệnh viện Thử Nghiệm'), findsOneWidget);
  });

  testWidgets('Bản đồ mở từ SOS không GPS cũng có danh sách', (tester) async {
    latestLocation = {'latitude': 10.6, 'longitude': 106.6};
    await open(
      tester,
      Builder(
        builder: (_) =>
            MapViewScreen(elderly: AppState().relatives.first, alert: alert()),
      ),
      // Font của test rộng hơn chữ thật, màn hẹp sẽ báo tràn hàng nút.
      width: 800,
    );
    expect(facilityCalls.single.queryParameters['lat'], '10.6');
    expect(find.text('Bệnh viện Thử Nghiệm'), findsOneWidget);
    expect(find.text('VỊ TRÍ CUỐI CÙNG'), findsOneWidget);
    expect(find.text('VỊ TRÍ SỰ CỐ'), findsNothing);
  });
}
