import '../api/api_client.dart';
import 'token_storage.dart';
import '../../core/models/user_profile.dart';

/// Gọi các endpoint auth (register/login/profile) trên backend.
///
/// Backend trả về envelope `{success, data:{user, token}, message}`;
/// [ApiClient] đã unwrap về `data`, nên các hàm dưới nhận `{user, token}` hoặc
/// profile object trực tiếp.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  /// Đăng nhập bằng email + password. Trả về UserProfile + access token + refresh token.
  /// [remember] báo cho server biết phiên này được giữ 30 ngày (true) hay chỉ 1 ngày (false).
  Future<({UserProfile profile, String token, String refreshToken})> login(
    String email,
    String password, {
    bool remember = false,
  }) async {
    final data =
        await ApiClient.instance.post(
              '/api/auth/login',
              body: {
                'email': email,
                'password': password,
                'remember': remember,
              },
            )
            as Map<String, dynamic>;
    final user = (data['user'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    return (
      profile: _toProfile(user),
      token: (data['token'] as String?) ?? '',
      refreshToken: (data['refreshToken'] as String?) ?? '',
    );
  }

  /// Đăng nhập bằng ID token của Google (email phải đã đăng ký, chưa có thì server trả 404).
  Future<({UserProfile profile, String token, String refreshToken})>
  loginWithGoogle(String idToken, {bool remember = false}) async {
    final data =
        await ApiClient.instance.post(
              '/api/auth/google',
              body: {'idToken': idToken, 'remember': remember},
            )
            as Map<String, dynamic>;
    final user = (data['user'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    return (
      profile: _toProfile(user),
      token: (data['token'] as String?) ?? '',
      refreshToken: (data['refreshToken'] as String?) ?? '',
    );
  }

  /// Báo server thu hồi refresh token (best-effort: lỗi mạng cũng không chặn việc đăng xuất ở máy).
  Future<void> logout(String refreshToken) async {
    try {
      await ApiClient.instance.post(
        '/api/auth/logout',
        body: {'refreshToken': refreshToken},
      );
    } catch (_) {}
  }

  /// Ghi cache hồ sơ ngay sau đăng nhập (chỉ ghi khi phiên được "Ghi nhớ").
  Future<void> cacheProfile(UserProfile p) => TokenStorage.saveProfileCache({
    'id': p.id,
    'name': p.name,
    'email': p.email,
    'phone': p.phone,
    'avatarUrl': _toRelativeUrl(p.avatarUrl),
  });

  /// Hồ sơ đã cache lần đăng nhập trước, dùng để mở app khi không có mạng. Null nếu chưa có.
  Future<UserProfile?> cachedProfile() async {
    final user = await TokenStorage.loadProfileCache();
    return user == null ? null : _toProfile(user);
  }

  /// Đăng ký tài khoản mới. Trả về UserProfile + JWT (đăng nhập ngay sau đăng ký).
  Future<({UserProfile profile, String token})> register({
    required String email,
    required String password,
    String? name,
    String? phone,
  }) async {
    final body = <String, dynamic>{'email': email, 'password': password};
    if (name != null && name.isNotEmpty) body['name'] = name;
    if (phone != null && phone.isNotEmpty) body['phone'] = phone;
    final data =
        await ApiClient.instance.post('/api/auth/register', body: body)
            as Map<String, dynamic>;
    final user = (data['user'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final token = (data['token'] as String?) ?? '';
    return (profile: _toProfile(user), token: token);
  }

  /// Lấy profile hiện tại từ server (theo JWT).
  Future<UserProfile> getProfile() async {
    final data =
        await ApiClient.instance.get('/api/auth/profile')
            as Map<String, dynamic>;
    await TokenStorage.saveProfileCache(data);
    return _toProfile(data);
  }

  /// Cập nhật profile (name/phone/avatarUrl). Email không chỉnh sửa được
  /// (email là khóa đăng nhập).
  Future<UserProfile> updateProfile({
    String? name,
    String? phone,
    String? avatarUrl,
  }) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name;
    if (phone != null) body['phone'] = phone;
    if (avatarUrl != null) body['avatarUrl'] = _toRelativeUrl(avatarUrl);
    final data =
        await ApiClient.instance.put('/api/auth/profile', body: body)
            as Map<String, dynamic>;
    await TokenStorage.saveProfileCache(data);
    return _toProfile(data);
  }

  /// Upload ảnh đại diện tài khoản (multipart PUT /api/auth/avatar).
  /// Trả về profile có `avatarUrl` trỏ tới file đã lưu trên server.
  Future<UserProfile> uploadAvatar(String localPath) async {
    final data = await ApiClient.instance.uploadMultipart(
      '/api/auth/avatar',
      filePath: localPath,
    );
    return _toProfile(data);
  }

  /// Backend lưu avatar dạng tương đối `/uploads/...`; ghép base URL của client để hiển thị.
  String _toAbsoluteUrl(String url) {
    if (url.isEmpty) return '';
    if (url.startsWith('/')) return '${ApiClient.instance.baseUrl}$url';
    return url;
  }

  /// Ngược lại của [_toAbsoluteUrl], để không lưu host vào DB.
  String _toRelativeUrl(String url) {
    final base = ApiClient.instance.baseUrl;
    if (base.isNotEmpty && url.startsWith('$base/')) {
      return url.substring(base.length);
    }
    return url;
  }

  UserProfile _toProfile(Map<String, dynamic> user) {
    return UserProfile(
      id: (user['id'] ?? '').toString(),
      name: (user['name'] ?? '').toString(),
      email: (user['email'] ?? '').toString(),
      phone: (user['phone'] ?? '').toString(),
      avatarUrl: _toAbsoluteUrl((user['avatarUrl'] ?? '').toString()),
      avatarLocalPath: '',
    );
  }
}
