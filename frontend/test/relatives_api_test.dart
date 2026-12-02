import 'dart:convert';
import 'dart:io';

import 'package:kltn_thanhtruc/core/models/elderly_model.dart';
import 'package:kltn_thanhtruc/services/api/api_client.dart';
import 'package:kltn_thanhtruc/services/api/relatives_api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _base = 'http://localhost:8081';

ElderlyModel _model({String avatar = '', String device = '', int? age}) =>
    ElderlyModel(
      id: 7,
      name: 'Bà A',
      avatar: avatar,
      battery: 0,
      lastUpdated: DateTime(2026),
      status: 'safe',
      latitude: 0,
      longitude: 0,
      heartRate: 0,
      spo2: 0,
      isOffline: true,
      wearableDevice: device,
      isFallen: false,
      safeZoneRadius: 300,
      safeZoneLat: 10.8,
      safeZoneLng: 106.7,
      emergencyContacts: const [],
      address: '',
      age: age,
    );

Map<String, dynamic> _relativeJson({
  Map<String, dynamic>? status,
  Map<String, dynamic>? location,
}) => {
  'id': 7,
  'userId': 1,
  'name': 'Bà A',
  'avatar': '/uploads/avatars/1_7_1.png',
  'age': 70,
  'address': null,
  'safeZoneRadius': 300,
  'safeZoneLat': 10.8,
  'safeZoneLng': 106.7,
  'deviceElderlyId': 'ELDERLY-001',
  'wearableDevice': 'ELDERLY-001',
  'contacts': [],
  'latestLocation': location,
  'latestStatus': status,
};

String _envelope(Object? data) => json.encode({
  'success': true,
  'data': data,
  'message': 'ok',
  'errors': null,
});

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ApiClient.instance.configure(_base);
  });

  test(
    'uploadMultipart trả về phần data của envelope (không phải cả envelope)',
    () async {
      ApiClient.instance.setHttpClientForTesting(
        MockClient((req) async {
          expect(req.method, 'PUT');
          expect(req.url.path, '/api/relatives/7/avatar');
          return http.Response(
            _envelope(_relativeJson()),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      final file = File('${Directory.systemTemp.path}/avatar_regression.png')
        ..writeAsBytesSync([0x89, 0x50]);

      // Trước khi sửa: trả cả envelope nên _toElderly ném "type 'Null' is not a subtype of type 'num'"
      final updated = await RelativesApiService.instance.updateAvatar(
        7,
        file.path,
      );

      expect(updated.id, 7);
      expect(updated.avatar, '$_base/uploads/avatars/1_7_1.png');
    },
  );

  test(
    'gửi lên server avatar dạng tương đối và luôn kèm deviceElderlyId (rỗng = bỏ ghép)',
    () async {
      late Map<String, dynamic> sent;
      ApiClient.instance.setHttpClientForTesting(
        MockClient((req) async {
          sent = json.decode(req.body) as Map<String, dynamic>;
          return http.Response(
            _envelope(_relativeJson()),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      await RelativesApiService.instance.update(
        _model(avatar: '$_base/uploads/avatars/1_7_1.png', device: ''),
      );

      expect(sent['avatar'], '/uploads/avatars/1_7_1.png');
      expect(sent.containsKey('deviceElderlyId'), isTrue);
      expect(sent['deviceElderlyId'], '');
    },
  );

  test(
    'avatar ở máy chủ khác (ảnh trên mạng) giữ nguyên khi gửi lên',
    () async {
      late Map<String, dynamic> sent;
      ApiClient.instance.setHttpClientForTesting(
        MockClient((req) async {
          sent = json.decode(req.body) as Map<String, dynamic>;
          return http.Response(
            _envelope(_relativeJson()),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      await RelativesApiService.instance.update(
        _model(avatar: 'https://images.example.com/a.png'),
      );

      expect(sent['avatar'], 'https://images.example.com/a.png');
    },
  );

  test('lastUpdated lấy mốc mới nhất giữa trạng thái và vị trí', () async {
    ApiClient.instance.setHttpClientForTesting(
      MockClient((req) async {
        final data = [
          _relativeJson(
            status: {
              'batteryPercent': 50,
              'heartRateBpm': 80,
              'spo2Percent': null,
              'isOnline': true,
              'timestamp': '2026-10-11T10:00:00.000Z',
            },
            location: {
              'latitude': 10.9,
              'longitude': 106.8,
              'timestamp': '2026-10-11T10:30:00.000Z',
            },
          ),
        ];
        return http.Response(
          _envelope(data),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final list = await RelativesApiService.instance.list();

    expect(list.single.lastUpdated.toUtc(), DateTime.utc(2026, 10, 11, 10, 30));
    expect(list.single.battery, 50);
    expect(list.single.isOffline, isFalse);
  });

  test('ElderlyModel.copyWith: age null giữ nguyên, clearAge xóa tuổi', () {
    final e = _model(age: 70);
    expect(e.copyWith(age: null).age, 70);
    expect(e.copyWith(clearAge: true).age, isNull);
    expect(e.copyWith(age: 71).age, 71);
  });
}
