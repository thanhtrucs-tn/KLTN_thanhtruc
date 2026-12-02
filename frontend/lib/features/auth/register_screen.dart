import 'package:flutter/material.dart';
import '../../services/api/api_client.dart';
import '../../services/auth/auth_service.dart';
import '../../core/l10n/localization.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_colors.dart';
import 'widgets/auth_layout.dart';

/// Trang đăng ký tài khoản cho ứng dụng SOS Care (REST/JWT tới backend :8081).
class RegisterScreen extends StatefulWidget {
  /// Điền sẵn email (khi chuyển từ báo "email chưa có tài khoản" ở màn đăng nhập).
  final String? initialEmail;

  const RegisterScreen({super.key, this.initialEmail});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _usernameController = TextEditingController();
  late final TextEditingController _emailController = TextEditingController(
    text: widget.initialEmail ?? '',
  );
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  /// Xử lý đăng ký: gửi name(email→login)+email+password lên backend.
  Future<void> _handleRegister() async {
    final name = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    if (name.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(Localization.translate('fillAllFields')),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    if (!_isValidEmail(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(Localization.translate('invalidEmail')),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    if (password != confirmPassword) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(Localization.translate('passwordMismatch')),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await AuthService.instance.register(
        email: email,
        password: password,
        name: name,
      );
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đăng ký thành công. Vui lòng đăng nhập.'),
          backgroundColor: AppColors.successDeep,
        ),
      );
      Navigator.pop(context); // Quay lại trang đăng nhập
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.danger),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không kết nối được tới máy chủ'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  /// Kiểm tra định dạng email cơ bản.
  bool _isValidEmail(String value) {
    return RegExp(r"^[^\s@]+@[^\s@]+\.[^\s@]+$").hasMatch(value.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      showBack: true,
      title: Localization.translate('authRegisterTitle'),
      subtitle: Localization.translate('authRegisterSub'),
      footer: AuthSwitchLine(
        question: Localization.translate('authHaveAccount'),
        action: Localization.translate('authLoginButton'),
        onTap: () => Navigator.maybePop(context),
      ),
      children: [
        // Họ tên được gửi lên backend dưới dạng `name`.
        AuthField(
          label: Localization.translate('username'),
          icon: AppIcons.user,
          controller: _usernameController,
          maxLength: 32,
        ),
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
        ),
        AuthField(
          label: Localization.translate('confirmPassword'),
          icon: AppIcons.lock,
          controller: _confirmPasswordController,
          isPassword: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _handleRegister(),
        ),
        const SizedBox(height: 6),
        AuthButton(
          label: Localization.translate('authRegisterButton'),
          loading: _isLoading,
          onPressed: _handleRegister,
        ),
      ],
    );
  }
}
