import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kltn_thanhtruc/core/models/user_profile.dart';
import 'package:kltn_thanhtruc/core/state/app_state.dart';
import 'package:kltn_thanhtruc/features/alerts/alerts_screen.dart';
import 'package:kltn_thanhtruc/services/api/api_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Nhớ tab đang mở khi tải lại trang, và kéo xuống để tải lại dữ liệu.
void main() {
  final requests = <String>[];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    requests.clear();
    ApiClient.instance.configure('http://localhost:8081');
    ApiClient.instance.setHttpClientForTesting(
      MockClient((req) async {
        requests.add('${req.method} ${req.url.path}');
        return http.Response(
          json.encode({'success': true, 'data': [], 'message': 'ok'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
  });

  test('tải lại trang thì mở lại đúng tab đang đứng', () async {
    AppState().setNavIndex(2);
    await pumpEventQueue();
    final saved = (await SharedPreferences.getInstance()).getInt('nav_tab');
    expect(saved, 2);

    // Mô phỏng app chạy lại: bộ nhớ về 0, trong máy vẫn còn tab đã lưu.
    AppState().setNavIndex(0);
    await pumpEventQueue();
    SharedPreferences.setMockInitialValues({'nav_tab': 2});
    await AppState().restoreSession(UserProfile.defaultProfile());

    expect(AppState().currentNavIndex, 2);
  });

  test('đăng nhập mới thì luôn vào Trang chủ', () async {
    SharedPreferences.setMockInitialValues({'nav_tab': 3});

    await AppState().setCurrentAccount(
      UserProfile.defaultProfile(),
      'access',
      'refresh',
    );

    expect(AppState().currentNavIndex, 0);
  });

  test('đăng xuất thì quên tab đã lưu', () async {
    AppState().setNavIndex(4);
    await pumpEventQueue();

    await AppState().logout();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('nav_tab'), isNull);
    expect(AppState().currentNavIndex, 0);
  });

  testWidgets('kéo xuống ở màn Lịch sử thì tải lại người thân và cảnh báo', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AlertsScreen()));
    await tester.pumpAndSettle();
    requests.clear();

    await tester.fling(
      find.byType(RefreshIndicator),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();

    expect(requests, contains('GET /api/relatives'));
    expect(requests, contains('GET /api/alerts'));
  });
}
