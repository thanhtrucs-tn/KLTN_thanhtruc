import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Kết quả chọn tài khoản Google: email để hiển thị, [idToken] để backend xác minh.
typedef GoogleCredential = ({String email, String idToken});

/// Bọc thư viện đăng nhập Google. App chỉ lấy ID token rồi gửi backend (`/api/auth/google`);
/// phiên đăng nhập của app vẫn là JWT riêng, không giữ phiên Google.
///
/// Cần Web Client ID truyền lúc chạy/build: `--dart-define=GOOGLE_CLIENT_ID=xxx.apps.googleusercontent.com`
/// (phải trùng `GOOGLE_CLIENT_ID` ở backend). Chạy bằng F5 thì mã này khai trong `.vscode/launch.json`.
class GoogleAuthService {
  GoogleAuthService._();
  static final GoogleAuthService instance = GoogleAuthService._();

  static const String clientId = String.fromEnvironment('GOOGLE_CLIENT_ID');

  /// Có hiện nút Google không: chỉ Android và web hỗ trợ.
  static bool get isSupported =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.android;

  /// Đã truyền Web Client ID lúc build chưa. Chưa thì nút vẫn hiện, bấm vào sẽ báo cần cấu hình.
  static bool get isConfigured => clientId.isNotEmpty;

  Future<void>? _init;

  /// Khởi tạo thư viện một lần duy nhất. Android cần client ID ở `serverClientId` mới có ID token.
  Future<void> ensureInitialized() =>
      _init ??= GoogleSignIn.instance.initialize(
        clientId: kIsWeb ? clientId : null,
        serverClientId: kIsWeb ? null : clientId,
      );

  static GoogleCredential? _toCredential(GoogleSignInAccount account) {
    final token = account.authentication.idToken;
    return token == null ? null : (email: account.email, idToken: token);
  }

  /// Trên web, người dùng bấm nút do Google vẽ nên kết quả về qua luồng này.
  Stream<GoogleCredential> get webSignIns => GoogleSignIn
      .instance
      .authenticationEvents
      .map(
        (e) => e is GoogleSignInAuthenticationEventSignIn
            ? _toCredential(e.user)
            : null,
      )
      .where((c) => c != null)
      .cast<GoogleCredential>();

  /// Mở hộp chọn tài khoản (Android). Trả null khi người dùng tự đóng.
  Future<GoogleCredential?> signIn() async {
    await ensureInitialized();
    try {
      final credential = _toCredential(
        await GoogleSignIn.instance.authenticate(),
      );
      if (credential == null) throw StateError('Google không trả ID token');
      return credential;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  /// Quên tài khoản Google vừa chọn để lần sau được chọn lại.
  Future<void> signOut() async {
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }
}
