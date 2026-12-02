import 'package:flutter/material.dart';
import '../../services/api/api_client.dart';
import '../../services/auth/auth_service.dart';
import '../../services/realtime/device_event_service.dart';
import '../../services/auth/google_auth_service.dart';
import '../../services/auth/token_storage.dart';
import '../../core/models/user_profile.dart';
import '../../core/state/app_state.dart';
import '../../core/l10n/localization.dart';
import '../../app/main_shell.dart';
import 'register_screen.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_colors.dart';
import 'widgets/auth_layout.dart';
import 'widgets/google_login_button.dart';

/// Trang đăng nhập cho ứng dụng SOS Care (REST/JWT tới backend :8081).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _rememberMe = true; // mặc định giữ đăng nhập; ai không muốn thì bỏ tick
  bool _isLoading = false;

  /// Email Google vừa chọn mà chưa đăng ký: hiện khung báo kèm nút đăng ký.
  String? _unregisteredEmail;

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Tải email đã ghi nhớ (không lưu mật khẩu — chỉ username/email).
  Future<void> _loadSavedCredentials() async {
    final rm = await TokenStorage.loadRememberMe();
    if (!mounted) return;
    setState(() {
      _rememberMe = rm.remember;
      if (rm.remember && rm.username.isNotEmpty) {
        _emailController.text = rm.username;
      }
    });
  }

  /// Xử lý đăng nhập: gọi backend, lưu JWT, tải dữ liệu, kết nối realtime.
  Future<void> _handleLogin() async {
    final email = _emailController.text.trim();
    // Không trim mật khẩu: dấu cách đầu/cuối có thể là một phần của mật khẩu.
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(Localization.translate('fillAllFields')),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final result = await AuthService.instance.login(
        email,
        password,
        remember: _rememberMe,
      );
      await _finishLogin(email, result);
    } on ApiException catch (e) {
      _showError(e.message);
    } catch (_) {
      _showError('Không kết nối được tới máy chủ');
    }
  }

  /// Đăng nhập bằng Google. Chỉ vào được khi email đã đăng ký bằng form.
  Future<void> _handleGoogle(GoogleCredential credential) async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _unregisteredEmail = null;
    });

    try {
      final result = await AuthService.instance.loginWithGoogle(
        credential.idToken,
        remember: _rememberMe,
      );
      await _finishLogin(credential.email, result);
    } on ApiException catch (e) {
      if (e.statusCode == 404 && mounted) {
        setState(() {
          _isLoading = false;
          _unregisteredEmail = credential.email;
        });
      } else {
        _showError(e.message);
      }
    } catch (_) {
      _showError('Không kết nối được tới máy chủ');
    } finally {
      await GoogleAuthService.instance.signOut();
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() => _isLoading = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.danger),
    );
  }

  /// Lưu phiên, kết nối realtime và vào app (dùng chung cho mật khẩu và Google).
  Future<void> _finishLogin(
    String email,
    ({UserProfile profile, String token, String refreshToken}) result,
  ) async {
    await TokenStorage.saveRememberMe(email, _rememberMe);
    await AppState().setCurrentAccount(
      result.profile,
      result.token,
      result.refreshToken,
      remember: _rememberMe,
    );
    DeviceEventService().reauthenticate(result.token);

    if (!mounted) return;
    setState(() => _isLoading = false);

    final messenger = ScaffoldMessenger.of(context);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const MainShell()),
    );
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Đăng nhập thành công'),
        backgroundColor: AppColors.successDeep,
        duration: Duration(seconds: 2),
      ),
    );
  }

  /// Khung đỏ nhạt khi email Google chưa có tài khoản.
  Widget _notRegisteredBanner(String email, bool isDark) {
    final color = isDark ? AppColors.dangerOnDark : AppColors.dangerDeep;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 4),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.dangerNight
            : AppColors.dangerSoft.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            Localization.translate('authNotRegistered'),
            style: TextStyle(fontWeight: FontWeight.w700, color: color),
          ),
          const SizedBox(height: 2),
          Text(email, style: TextStyle(fontSize: 13, color: color)),
          TextButton(
            onPressed: () => _openRegister(email),
            style: TextButton.styleFrom(
              foregroundColor: color,
              padding: EdgeInsets.zero,
            ),
            child: Text(
              Localization.translate('registerNow'),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openRegister([String? email]) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => RegisterScreen(initialEmail: email)),
  );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.primary : AppColors.royal;

    return AuthLayout(
      title: Localization.translate('authLoginTitle'),
      subtitle: Localization.translate('authLoginSub'),
      footer: AuthSwitchLine(
        question: Localization.translate('noAccount'),
        action: Localization.translate('registerNow'),
        onTap: _openRegister,
      ),
      children: [
        if (_unregisteredEmail != null)
          _notRegisteredBanner(_unregisteredEmail!, isDark),
        AuthField(
          label: Localization.translate('email'),
          icon: AppIcons.email,
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          maxLength: 48,
        ),
        AuthField(
          label: Localization.translate('password'),
          icon: AppIcons.lock,
          controller: _passwordController,
          isPassword: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _handleLogin(),
        ),
        // Ghi nhớ đăng nhập
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _rememberMe = !_rememberMe),
          child: Row(
            children: [
              Checkbox(
                value: _rememberMe,
                activeColor: accent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
                onChanged: (value) =>
                    setState(() => _rememberMe = value ?? false),
              ),
              Text(
                Localization.translate('rememberMe'),
                style: TextStyle(
                  fontSize: 14.5,
                  color: isDark ? AppColors.white : AppColors.ink900,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AuthButton(
          label: Localization.translate('authLoginButton'),
          loading: _isLoading,
          onPressed: _handleLogin,
        ),
        // Đăng nhập Google (Android và web).
        if (GoogleAuthService.isSupported) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    Localization.translate('authOr'),
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? AppColors.ink400 : AppColors.ink500,
                    ),
                  ),
                ),
                const Expanded(child: Divider()),
              ],
            ),
          ),
          GoogleLoginButton(
            enabled: !_isLoading,
            onCredential: _handleGoogle,
            onError: () =>
                _showError(Localization.translate('authGoogleFailed')),
          ),
        ],
      ],
    );
  }
}
