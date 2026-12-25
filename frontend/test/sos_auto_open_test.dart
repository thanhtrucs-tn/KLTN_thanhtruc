import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kltn_thanhtruc/app/main_shell.dart';
import 'package:kltn_thanhtruc/core/models/alert_model.dart';
import 'package:kltn_thanhtruc/core/state/app_state.dart';
import 'package:kltn_thanhtruc/features/alerts/alert_detail_screen.dart';
import 'package:kltn_thanhtruc/services/api/api_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SOS tới thì màn cảnh báo phải tự bật, dù đang ở tab nào.
void main() {
  AlertModel sos(String id) => AlertModel(
    id: id,
    elderlyId: 7,
    elderlyName: 'Bà A',
    time: DateTime.now(),
    locationName: '',
    urgency: 'critical',
    message: 'SOS khẩn cấp: Bà A',
    acknowledged: false,
    read: false,
    type: 'sos',
    latitude: 0,
    longitude: 0,
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ApiClient.instance.configure('http://localhost:8081');
    ApiClient.instance.setHttpClientForTesting(
      MockClient(
        (_) async => http.Response(
          json.encode({'success': true, 'data': [], 'message': 'ok'}),
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// [afterLogin]: mở như màn đăng nhập, tức thay trang bằng một route không tên.
  Future<void> openShell(
    WidgetTester tester,
    int tab, {
    bool afterLogin = false,
  }) async {
    // Font của test rộng hơn chữ thật nên dùng khung rộng để khỏi báo tràn.
    tester.view.physicalSize = const Size(1000, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    AppState().setNavIndex(tab);
    await tester.pumpWidget(
      MaterialApp(home: afterLogin ? const SizedBox() : const MainShell()),
    );
    if (afterLogin) {
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .pushReplacement(
            MaterialPageRoute(builder: (_) => const MainShell()),
          );
    }
    await settle(tester);
  }

  testWidgets('đang ở tab Cài đặt: tự bật một lần, đóng rồi không bật lại', (
    tester,
  ) async {
    await openShell(tester, 4);
    AppState().upsertAlert(sos('a1'));
    await settle(tester);
    expect(find.byType(AlertDetailScreen), findsOneWidget);

    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await settle(tester);
    expect(find.byType(AlertDetailScreen), findsNothing);
    expect(AppState().activeAlert, isNull);

    // Có SOS mới thì lại bật.
    AppState().upsertAlert(sos('a2'));
    await settle(tester);
    expect(find.byType(AlertDetailScreen), findsOneWidget);
    AppState().dismissAlert('a2');
  });

  testWidgets('vừa đăng nhập xong (route không tên) vẫn tự bật', (
    tester,
  ) async {
    await openShell(tester, 0, afterLogin: true);
    AppState().upsertAlert(sos('b1'));
    await settle(tester);
    expect(find.byType(AlertDetailScreen), findsOneWidget);
    AppState().dismissAlert('b1');
  });
}
