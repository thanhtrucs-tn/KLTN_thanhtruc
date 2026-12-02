import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Nơi thật sự ghi/đọc chuỗi bí mật. Tách ra để test thay bằng bản trong RAM.
abstract class SecretBackend {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Mặc định: flutter_secure_storage (Keystore trên Android, WebCrypto trên web).
/// Nếu nền tảng không hỗ trợ/lỗi thì rơi về SharedPreferences để app vẫn dùng được.
class _DefaultSecretBackend implements SecretBackend {
  final _secure = const FlutterSecureStorage();

  @override
  Future<String?> read(String key) async {
    try {
      return await _secure.read(key: key);
    } catch (e) {
      debugPrint('SecureStorage đọc lỗi, dùng SharedPreferences: $e');
      return (await SharedPreferences.getInstance()).getString('fallback_$key');
    }
  }

  @override
  Future<void> write(String key, String value) async {
    try {
      await _secure.write(key: key, value: value);
    } catch (e) {
      debugPrint('SecureStorage ghi lỗi, dùng SharedPreferences: $e');
      await (await SharedPreferences.getInstance()).setString(
        'fallback_$key',
        value,
      );
    }
  }

  @override
  Future<void> delete(String key) async {
    try {
      await _secure.delete(key: key);
    } catch (_) {}
    await (await SharedPreferences.getInstance()).remove('fallback_$key');
  }
}

/// Lưu phiên đăng nhập: access token + refresh token.
///
/// Hai khái niệm khác nhau:
/// - **Refresh** (làm mới): luôn chạy. Access token ngắn hạn hết hạn thì [ApiClient]
///   dùng refresh token để lấy token mới, nên phiên không đứt giữa chừng.
/// - **Ghi nhớ đăng nhập**: chỉ quyết định refresh token có được GHI XUỐNG MÁY hay không.
///   Tick → ghi vào secure storage, mở lại app vẫn đăng nhập (tối đa 30 ngày).
///   Không tick → token chỉ nằm trong RAM, tắt app là mất phiên.
///
/// Không bao giờ lưu mật khẩu.
class TokenStorage {
  TokenStorage._();
  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';
  static const _legacyTokenKey =
      'jwt_token'; // bản cũ: JWT 90 ngày trong SharedPreferences
  static const _usernameKey = 'saved_username';
  static const _rememberKey = 'remember_me';
  static const _profileCacheKey = 'cached_profile';

  static SecretBackend _backend = _DefaultSecretBackend();

  /// Test seam: thay nơi lưu bí mật bằng bản trong RAM.
  @visibleForTesting
  static void setBackendForTesting(SecretBackend backend) {
    _backend = backend;
    resetMemoryForTesting();
  }

  @visibleForTesting
  static void resetMemoryForTesting() {
    _memoryAccess = null;
    _memoryRefresh = null;
    _persisted = false;
    _loaded = false;
  }

  static String? _memoryAccess;
  static String? _memoryRefresh;

  /// true nếu phiên hiện tại đã được ghi xuống máy (người dùng tick "Ghi nhớ").
  static bool _persisted = false;
  static bool _loaded = false;

  /// Lưu cặp token sau khi đăng nhập. [persist] = người dùng có tick "Ghi nhớ" hay không.
  static Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    required bool persist,
  }) async {
    _memoryAccess = accessToken;
    _memoryRefresh = refreshToken;
    _persisted = persist;
    _loaded = true;
    await _removeLegacy();
    if (persist) {
      await _backend.write(_accessKey, accessToken);
      await _backend.write(_refreshKey, refreshToken);
    } else {
      await _backend.delete(_accessKey);
      await _backend.delete(_refreshKey);
    }
  }

  /// Cập nhật cặp token sau mỗi lần refresh. Giữ nguyên lựa chọn ghi nhớ của phiên.
  static Future<void> updateTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _memoryAccess = accessToken;
    _memoryRefresh = refreshToken;
    if (_persisted) {
      await _backend.write(_accessKey, accessToken);
      await _backend.write(_refreshKey, refreshToken);
    }
  }

  static Future<void> _ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    await _removeLegacy();
    final access = await _backend.read(_accessKey);
    final refresh = await _backend.read(_refreshKey);
    if (refresh != null && refresh.isNotEmpty) {
      _memoryAccess = access;
      _memoryRefresh = refresh;
      _persisted = true;
    }
  }

  /// Token cũ (90 ngày, chữ thường, không có refresh) không còn dùng được nữa: xoá luôn.
  static Future<void> _removeLegacy() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (p.containsKey(_legacyTokenKey)) await p.remove(_legacyTokenKey);
    } catch (_) {}
  }

  static Future<String?> getToken() async {
    await _ensureLoaded();
    final t = _memoryAccess;
    return (t == null || t.isEmpty) ? null : t;
  }

  static Future<String?> getRefreshToken() async {
    await _ensureLoaded();
    final t = _memoryRefresh;
    return (t == null || t.isEmpty) ? null : t;
  }

  /// Đăng xuất: xoá sạch token (RAM + máy) và hồ sơ đã cache. Giữ lại email "ghi nhớ" để điền sẵn.
  static Future<void> clearToken() async {
    _memoryAccess = null;
    _memoryRefresh = null;
    _persisted = false;
    _loaded = true;
    await _backend.delete(_accessKey);
    await _backend.delete(_refreshKey);
    await _removeLegacy();
    final p = await SharedPreferences.getInstance();
    await p.remove(_profileCacheKey);
  }

  /// Cache hồ sơ người dùng để mở app được khi mất mạng (không có thông tin nhạy cảm).
  static Future<void> saveProfileCache(Map<String, dynamic> user) async {
    if (!_persisted) return; // phiên không ghi nhớ thì không để lại gì trên máy
    final p = await SharedPreferences.getInstance();
    await p.setString(_profileCacheKey, json.encode(user));
  }

  static Future<Map<String, dynamic>?> loadProfileCache() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_profileCacheKey);
    if (raw == null) return null;
    try {
      return json.decode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Lưu remember-me: chỉ lưu username/email (không lưu password).
  static Future<void> saveRememberMe(String username, bool remember) async {
    final p = await SharedPreferences.getInstance();
    if (remember) {
      await p.setString(_usernameKey, username);
      await p.setBool(_rememberKey, true);
    } else {
      await p.remove(_usernameKey);
      await p.setBool(_rememberKey, false);
    }
  }

  /// Đọc remember-me: trả về username đã lưu + trạng thái remember.
  static Future<({String username, bool remember})> loadRememberMe() async {
    final p = await SharedPreferences.getInstance();
    return (
      username: p.getString(_usernameKey) ?? '',
      // Mặc định bật: đa số người dùng muốn giữ đăng nhập
      remember: p.getBool(_rememberKey) ?? true,
    );
  }
}
