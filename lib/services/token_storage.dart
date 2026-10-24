import 'package:shared_preferences/shared_preferences.dart';

/// Lưu trữ JWT + remember-me trong SharedPreferences.
///
/// Chỉ lưu JWT (KHÔNG lưu mật khẩu — thay cho plaintext password cũ).
/// - JWT luôn nằm trong bộ nhớ của phiên hiện tại.
/// - Chỉ ghi JWT xuống SharedPreferences khi người dùng chọn "Ghi nhớ đăng nhập",
///   nhờ đó app khôi phục được phiên sau khi reload/khởi động lại.
/// - Remember-me cũng lưu email để autofill.
class TokenStorage {
  TokenStorage._();
  static const _tokenKey = 'jwt_token';
  static const _usernameKey = 'saved_username';
  static const _rememberKey = 'remember_me';

  /// Token của phiên đang chạy. Giữ riêng để trường hợp không "ghi nhớ"
  /// vẫn dùng được trong phiên hiện tại nhưng mất khi app khởi động lại.
  static String? _memoryToken;

  static Future<void> saveToken(String token, {bool persist = true}) async {
    _memoryToken = token;
    final p = await SharedPreferences.getInstance();
    if (persist) {
      await p.setString(_tokenKey, token);
    } else {
      await p.remove(_tokenKey);
    }
  }

  static Future<String?> getToken() async {
    if (_memoryToken != null && _memoryToken!.isNotEmpty) return _memoryToken;
    final p = await SharedPreferences.getInstance();
    final saved = p.getString(_tokenKey);
    if (saved != null && saved.isNotEmpty) _memoryToken = saved;
    return saved;
  }

  static Future<void> clearToken() async {
    _memoryToken = null;
    final p = await SharedPreferences.getInstance();
    await p.remove(_tokenKey);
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
      remember: p.getBool(_rememberKey) ?? false,
    );
  }
}