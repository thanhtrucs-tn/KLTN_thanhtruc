import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kltn_thanhtruc/services/api/api_client.dart';
import 'package:kltn_thanhtruc/services/auth/token_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Nơi lưu bí mật trong RAM, thay cho flutter_secure_storage khi test.
class _MemoryBackend implements SecretBackend {
  final Map<String, String> data = {};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<void> delete(String key) async => data.remove(key);
}

String _env(Object? data) => json.encode({
  'success': true,
  'data': data,
  'message': 'ok',
  'errors': null,
});

http.Response _json(int status, Object? body) => http.Response(
  json.encode(body),
  status,
  headers: {'content-type': 'application/json'},
);

void main() {
  late _MemoryBackend backend;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = _MemoryBackend();
    TokenStorage.setBackendForTesting(backend);
    ApiClient.instance.configure('http://localhost:8081');
    ApiClient.instance.onUnauthorized = null;
    ApiClient.instance.onTokenRefreshed = null;
  });

  group('TokenStorage: "Ghi nhớ đăng nhập" khác với refresh', () {
    test('ghi nhớ = lưu xuống máy, khởi động lại app vẫn đọc được', () async {
      await TokenStorage.saveSession(
        accessToken: 'a1',
        refreshToken: 'r1',
        persist: true,
      );
      expect(backend.data['refresh_token'], 'r1');

      TokenStorage.resetMemoryForTesting(); // giả lập tắt rồi mở lại app
      expect(await TokenStorage.getRefreshToken(), 'r1');
      expect(await TokenStorage.getToken(), 'a1');
    });

    test('không ghi nhớ = chỉ nằm trong RAM, mở lại app là mất', () async {
      await TokenStorage.saveSession(
        accessToken: 'a1',
        refreshToken: 'r1',
        persist: false,
      );
      expect(backend.data, isEmpty);
      expect(
        await TokenStorage.getRefreshToken(),
        'r1',
      ); // trong phiên vẫn dùng được để refresh

      TokenStorage.resetMemoryForTesting();
      expect(await TokenStorage.getRefreshToken(), isNull);
    });

    test('refresh giữ nguyên lựa chọn ghi nhớ của phiên', () async {
      await TokenStorage.saveSession(
        accessToken: 'a1',
        refreshToken: 'r1',
        persist: false,
      );
      await TokenStorage.updateTokens(accessToken: 'a2', refreshToken: 'r2');
      expect(
        backend.data,
        isEmpty,
        reason: 'phiên không ghi nhớ thì refresh cũng không được ghi xuống máy',
      );

      await TokenStorage.saveSession(
        accessToken: 'a1',
        refreshToken: 'r1',
        persist: true,
      );
      await TokenStorage.updateTokens(accessToken: 'a2', refreshToken: 'r2');
      expect(backend.data['refresh_token'], 'r2');
    });

    test('đăng xuất xoá sạch token ở cả RAM lẫn máy', () async {
      await TokenStorage.saveSession(
        accessToken: 'a1',
        refreshToken: 'r1',
        persist: true,
      );
      await TokenStorage.clearToken();
      expect(backend.data, isEmpty);
      expect(await TokenStorage.getToken(), isNull);
      expect(await TokenStorage.getRefreshToken(), isNull);
    });

    test(
      'token cũ (jwt_token trong SharedPreferences) bị xoá, không dùng nữa',
      () async {
        SharedPreferences.setMockInitialValues({'jwt_token': 'old'});
        TokenStorage.resetMemoryForTesting();
        expect(await TokenStorage.getToken(), isNull);
        final p = await SharedPreferences.getInstance();
        expect(p.containsKey('jwt_token'), isFalse);
      },
    );
  });

  group('ApiClient: tự làm mới phiên khi gặp 401', () {
    test('401 → refresh → gửi lại request với token mới', () async {
      await TokenStorage.saveSession(
        accessToken: 'old',
        refreshToken: 'r1',
        persist: true,
      );
      final seen = <String>[];
      String? pushed;
      ApiClient.instance.onTokenRefreshed = (t) => pushed = t;
      ApiClient.instance.setHttpClientForTesting(
        MockClient((req) async {
          if (req.url.path == '/api/auth/refresh') {
            expect(json.decode(req.body)['refreshToken'], 'r1');
            return _json(
              200,
              json.decode(_env({'token': 'new', 'refreshToken': 'r2'})),
            );
          }
          seen.add(req.headers['Authorization'] ?? '');
          if (req.headers['Authorization'] == 'Bearer new') {
            return _json(200, json.decode(_env({'ok': true})));
          }
          return _json(401, {'message': 'Token hết hạn'});
        }),
      );

      final data = await ApiClient.instance.get('/api/relatives');
      expect(data, {'ok': true});
      expect(seen, ['Bearer old', 'Bearer new']);
      expect(await TokenStorage.getRefreshToken(), 'r2');
      expect(pushed, 'new');
    });

    test('nhiều request cùng 401 chỉ gọi refresh đúng 1 lần', () async {
      await TokenStorage.saveSession(
        accessToken: 'old',
        refreshToken: 'r1',
        persist: true,
      );
      var refreshCalls = 0;
      ApiClient.instance.setHttpClientForTesting(
        MockClient((req) async {
          if (req.url.path == '/api/auth/refresh') {
            refreshCalls++;
            await Future<void>.delayed(const Duration(milliseconds: 30));
            return _json(
              200,
              json.decode(_env({'token': 'new', 'refreshToken': 'r2'})),
            );
          }
          return req.headers['Authorization'] == 'Bearer new'
              ? _json(200, json.decode(_env({'ok': true})))
              : _json(401, {'message': 'hết hạn'});
        }),
      );

      final results = await Future.wait([
        ApiClient.instance.get('/api/a'),
        ApiClient.instance.get('/api/b'),
        ApiClient.instance.get('/api/c'),
      ]);
      expect(results, everyElement({'ok': true}));
      expect(refreshCalls, 1);
    });

    test(
      'refresh bị từ chối (hết hạn/thu hồi) → xoá token + onUnauthorized',
      () async {
        await TokenStorage.saveSession(
          accessToken: 'old',
          refreshToken: 'r1',
          persist: true,
        );
        var kicked = 0;
        ApiClient.instance.onUnauthorized = () => kicked++;
        ApiClient.instance.setHttpClientForTesting(
          MockClient((req) async {
            if (req.url.path == '/api/auth/refresh') {
              return _json(401, {'message': 'hết hạn'});
            }
            return _json(401, {'message': 'hết hạn'});
          }),
        );

        await expectLater(
          ApiClient.instance.get(
            '/api/auth/profile',
          ), // đường dẫn có /auth/ nhưng vẫn phải được xử lý 401
          throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'statusCode', 401),
          ),
        );
        expect(kicked, 1);
        expect(await TokenStorage.getRefreshToken(), isNull);
        expect(backend.data, isEmpty);
      },
    );

    test('mất mạng khi refresh → KHÔNG đăng xuất, token vẫn còn', () async {
      await TokenStorage.saveSession(
        accessToken: 'old',
        refreshToken: 'r1',
        persist: true,
      );
      var kicked = 0;
      ApiClient.instance.onUnauthorized = () => kicked++;
      ApiClient.instance.setHttpClientForTesting(
        MockClient((req) async {
          if (req.url.path == '/api/auth/refresh') {
            throw TimeoutException('mạng chậm');
          }
          return _json(401, {'message': 'hết hạn'});
        }),
      );

      await expectLater(
        ApiClient.instance.get('/api/relatives'),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 0),
        ),
      );
      expect(kicked, 0);
      expect(await TokenStorage.getRefreshToken(), 'r1');
    });

    test('server 5xx khi refresh cũng không bị coi là hết phiên', () async {
      await TokenStorage.saveSession(
        accessToken: 'old',
        refreshToken: 'r1',
        persist: true,
      );
      var kicked = 0;
      ApiClient.instance.onUnauthorized = () => kicked++;
      ApiClient.instance.setHttpClientForTesting(
        MockClient((req) async {
          if (req.url.path == '/api/auth/refresh') {
            return _json(503, {'message': 'bảo trì'});
          }
          return _json(401, {'message': 'hết hạn'});
        }),
      );

      await expectLater(
        ApiClient.instance.get('/api/relatives'),
        throwsA(isA<ApiException>()),
      );
      expect(kicked, 0);
      expect(await TokenStorage.getRefreshToken(), 'r1');
    });

    test(
      'đăng nhập sai mật khẩu (401 ở /auth/login) không kích hoạt refresh hay đăng xuất',
      () async {
        await TokenStorage.saveSession(
          accessToken: 'old',
          refreshToken: 'r1',
          persist: true,
        );
        var kicked = 0;
        var refreshCalls = 0;
        ApiClient.instance.onUnauthorized = () => kicked++;
        ApiClient.instance.setHttpClientForTesting(
          MockClient((req) async {
            if (req.url.path == '/api/auth/refresh') refreshCalls++;
            return _json(401, {'message': 'Email hoặc mật khẩu không đúng'});
          }),
        );

        await expectLater(
          ApiClient.instance.post(
            '/api/auth/login',
            body: {'email': 'a@b.c', 'password': 'x'},
          ),
          throwsA(
            isA<ApiException>().having(
              (e) => e.message,
              'message',
              'Email hoặc mật khẩu không đúng',
            ),
          ),
        );
        expect(kicked, 0);
        expect(refreshCalls, 0);
      },
    );

    test('lỗi mạng thường được bọc thành ApiException(statusCode 0)', () async {
      ApiClient.instance.setHttpClientForTesting(
        MockClient((req) async => throw TimeoutException('chậm')),
      );
      await expectLater(
        ApiClient.instance.get('/api/relatives'),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 0),
        ),
      );
    });
  });
}
