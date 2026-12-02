import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart' show XFile;

import '../realtime/device_event_mapper.dart';
import '../auth/token_storage.dart';

/// Lỗi chuẩn từ API: mang message + statusCode để UI hiển thị phù hợp.
/// statusCode = 0 nghĩa là lỗi đường truyền (mất mạng, timeout, server không phản hồi).
class ApiException implements Exception {
  final String message;
  final int statusCode;
  ApiException(this.message, [this.statusCode = 0]);
  @override
  String toString() => message;
}

/// Singleton HTTP client tới SOS Care backend (Express + JWT, port 8081).
///
/// - Base URL được resolve qua [DeviceEventMapper.resolveBackendUrl]
///   (tự đổi `localhost` → `10.0.2.2` trên Android emulator).
/// - Tự gắn `Authorization: Bearer <jwt>` từ [TokenStorage].
/// - Unwrap envelope `{success, data, message, errors}` — trả về `data`.
/// - HTTP 401 → tự làm mới phiên bằng refresh token rồi gửi lại request đúng 1 lần.
///   Chỉ khi refresh token bị từ chối (hết hạn/bị thu hồi) mới xóa token + báo
///   `onUnauthorized` (main.dart dùng để về login). Lỗi mạng KHÔNG làm mất phiên.
class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  String _baseUrl = '';
  void Function()? onUnauthorized;

  /// Gọi sau mỗi lần làm mới phiên thành công (main.dart dùng để nối lại socket bằng token mới).
  void Function(String accessToken)? onTokenRefreshed;

  /// Nhiều request cùng gặp 401 thì chỉ gọi refresh MỘT lần, các request còn lại chờ kết quả này.
  /// Cần thiết vì refresh token chỉ dùng được 1 lần (xoay vòng).
  Future<_RefreshResult>? _refreshing;

  static const _networkError = 'Không kết nối được tới máy chủ';

  /// HTTP client thật (tạo lười khi cần). Trong test, thay bằng MockClient qua
  /// [setHttpClientForTesting] để giả lập response mà không chạm network.
  http.Client? _httpClient;
  http.Client get _client => _httpClient ??= http.Client();

  /// Test seam: thay http.Client bằng mock (vd `package:http/testing` MockClient).
  @visibleForTesting
  void setHttpClientForTesting(http.Client client) => _httpClient = client;

  /// Thiết lập base URL (gọi 1 lần trong main.dart trước khi chạy app).
  void configure(String rawUrl) {
    _baseUrl = DeviceEventMapper.resolveBackendUrl(rawUrl);
  }

  String get baseUrl => _baseUrl;

  /// Năm hàm gọi REST tương ứng GET/POST/PUT/PATCH/DELETE. Tự gắn token, tự làm mới
  /// phiên khi gặp 401, lỗi thì ném ApiException.
  Future<dynamic> get(String path, {Map<String, String>? query}) async {
    return (await _send('GET', path, query: query))['data'];
  }

  Future<dynamic> post(String path, {Map<String, dynamic>? body}) async {
    return (await _send('POST', path, body: body))['data'];
  }

  Future<dynamic> put(String path, {Map<String, dynamic>? body}) async {
    return (await _send('PUT', path, body: body))['data'];
  }

  Future<dynamic> patch(String path, {Map<String, dynamic>? body}) async {
    return (await _send('PATCH', path, body: body))['data'];
  }

  Future<dynamic> delete(String path) async {
    return (await _send('DELETE', path))['data'];
  }

  /// Upload tệp (multipart/form-data) tới backend. Dùng cho ảnh đại diện.
  /// [filePath] là đường dẫn file local; backend nhận field [fileField] (mặc định "avatar").
  /// Giống get/post/put: trả về phần `data` của envelope, không phải cả envelope.
  Future<Map<String, dynamic>> uploadMultipart(
    String path, {
    required String filePath,
    String fileField = 'avatar',
  }) async {
    final base = _baseUrl.isEmpty ? path : '$_baseUrl$path';
    final uri = Uri.parse(base);
    // Đọc bằng XFile (có cả trên web, nơi filePath là blob URL) rồi gửi dạng bytes,
    // vì MultipartFile.fromPath dùng dart:io nên không chạy được trên web.
    final bytes = await XFile(filePath).readAsBytes();
    final res = await _withAuth(path, (token) async {
      // Mỗi lần gửi (kể cả gửi lại sau refresh) phải tạo request mới: request chỉ gửi được 1 lần.
      final req = http.MultipartRequest('PUT', uri);
      if (token != null) req.headers['Authorization'] = 'Bearer $token';
      req.files.add(
        http.MultipartFile.fromBytes(
          fileField,
          bytes,
          filename: 'avatar${_imageExtension(bytes)}',
        ),
      );
      final streamed = await _client
          .send(req)
          .timeout(const Duration(seconds: 60));
      return http.Response.fromStream(streamed);
    });
    final body = _parse(res);
    return (body['data'] as Map<String, dynamic>?) ?? <String, dynamic>{};
  }

  /// Đoán đuôi ảnh từ vài byte đầu: backend nhận ảnh dựa vào đuôi tên file khi
  /// trình duyệt/máy không gửi kèm loại file.
  String _imageExtension(List<int> b) {
    if (b.length > 3 && b[0] == 0x89 && b[1] == 0x50) return '.png';
    if (b.length > 3 && b[0] == 0x47 && b[1] == 0x49) return '.gif';
    if (b.length > 11 &&
        b[8] == 0x57 &&
        b[9] == 0x45 &&
        b[10] == 0x42 &&
        b[11] == 0x50) {
      return '.webp';
    }
    return '.jpg';
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
  }) async {
    final base = _baseUrl.isEmpty ? path : '$_baseUrl$path';
    final uri = query == null
        ? Uri.parse(base)
        : Uri.parse(base).replace(queryParameters: query);
    final res = await _withAuth(path, (token) async {
      final req = http.Request(method, uri);
      if (token != null) req.headers['Authorization'] = 'Bearer $token';
      if (body != null) {
        req.headers['Content-Type'] = 'application/json';
        req.body = json.encode(body);
      }
      final streamed = await _client
          .send(req)
          .timeout(const Duration(seconds: 15));
      return http.Response.fromStream(streamed);
    });
    return _parse(res);
  }

  /// Đăng nhập/đăng ký/làm mới/đăng xuất: 401 ở đây là lỗi nghiệp vụ của chính request
  /// (sai mật khẩu, refresh token sai...), không phải "access token hết hạn",
  /// nên KHÔNG được thử refresh hay đăng xuất.
  bool _isCredentialPath(String path) =>
      path.endsWith('/auth/login') ||
      path.endsWith('/auth/register') ||
      path.endsWith('/auth/refresh') ||
      path.endsWith('/auth/logout');

  /// Gửi request kèm access token. Gặp 401 thì làm mới phiên rồi gửi lại đúng 1 lần.
  /// Lỗi mạng/timeout được đổi thành [ApiException] (statusCode 0) để UI xử lý thống nhất.
  Future<http.Response> _withAuth(
    String path,
    Future<http.Response> Function(String? token) send,
  ) async {
    try {
      final token = await TokenStorage.getToken();
      final res = await send(token);
      if (res.statusCode != 401 || _isCredentialPath(path)) return res;

      // Đã có request khác làm mới xong trong lúc request này đang bay: chỉ cần gửi lại với token mới.
      final current = await TokenStorage.getToken();
      if (current != null && current != token) return await send(current);

      final result = await (_refreshing ??= _refreshSession().whenComplete(
        () => _refreshing = null,
      ));
      switch (result.state) {
        case _RefreshState.ok:
          return await send(result.accessToken);
        case _RefreshState.rejected:
          await TokenStorage.clearToken();
          onUnauthorized?.call();
          return res; // _parse sẽ ném ApiException(401)
        case _RefreshState.unreachable:
          throw ApiException(_networkError);
      }
    } on ApiException {
      rethrow;
    } catch (e) {
      // TimeoutException, SocketException, ClientException... đều là lỗi đường truyền.
      debugPrint('Lỗi mạng khi gọi $path: $e');
      throw ApiException(_networkError);
    }
  }

  /// Đổi refresh token lấy cặp token mới. Không đi qua [_withAuth] để khỏi lặp vô hạn.
  Future<_RefreshResult> _refreshSession() async {
    final refreshToken = await TokenStorage.getRefreshToken();
    if (refreshToken == null) {
      return const _RefreshResult(_RefreshState.rejected);
    }
    try {
      final url = _baseUrl.isEmpty
          ? '/api/auth/refresh'
          : '$_baseUrl/api/auth/refresh';
      final res = await _client
          .post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({'refreshToken': refreshToken}),
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final data =
            (json.decode(res.body) as Map<String, dynamic>)['data']
                as Map<String, dynamic>;
        final access = data['token'] as String;
        await TokenStorage.updateTokens(
          accessToken: access,
          refreshToken: data['refreshToken'] as String,
        );
        onTokenRefreshed?.call(access);
        return _RefreshResult(_RefreshState.ok, access);
      }
      // 400/401: refresh token sai, hết hạn hoặc đã bị thu hồi → phải đăng nhập lại.
      if (res.statusCode == 400 || res.statusCode == 401) {
        return const _RefreshResult(_RefreshState.rejected);
      }
      // 5xx và các lỗi khác: server đang gặp sự cố, KHÔNG được coi là phiên hết hạn.
      return const _RefreshResult(_RefreshState.unreachable);
    } catch (e) {
      debugPrint('Không làm mới được phiên (lỗi mạng): $e');
      return const _RefreshResult(_RefreshState.unreachable);
    }
  }

  Map<String, dynamic> _parse(http.Response res) {
    Map<String, dynamic> data;
    try {
      data = res.body.isEmpty
          ? <String, dynamic>{}
          : json.decode(res.body) as Map<String, dynamic>;
    } catch (_) {
      data = <String, dynamic>{};
    }
    if (res.statusCode == 401) {
      throw ApiException(
        (data['message'] as String?) ?? 'Phiên đăng nhập hết hạn',
        401,
      );
    }
    if (res.statusCode >= 400) {
      throw ApiException(
        (data['message'] as String?) ?? 'Lỗi máy chủ (${res.statusCode})',
        res.statusCode,
      );
    }
    return data;
  }
}

enum _RefreshState { ok, rejected, unreachable }

class _RefreshResult {
  final _RefreshState state;
  final String? accessToken;
  const _RefreshResult(this.state, [this.accessToken]);
}
