import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_icons.dart';
import '../../../core/l10n/localization.dart';
import '../../../ui/common/app_icon.dart';
import '../../../ui/mascot/lively_mascot.dart';
import '../../../ui/common/motion.dart';

/// Khung chung cho màn Đăng nhập / Đăng ký: phần trên nền xanh có mascot chuyển động và vài
/// biểu tượng bay nhẹ, phần dưới là tấm trắng bo góc trên chứa tiêu đề, form và dòng chuyển màn.
class AuthLayout extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;
  final Widget footer;
  final bool showBack;

  const AuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    required this.footer,
    this.showBack = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.white : AppColors.ink900;
    final muted = isDark ? AppColors.ink300 : AppColors.ink700;
    return Scaffold(
      backgroundColor: AppColors.royal,
      body: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                children: [
                  _Hero(showBack: showBack),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.ink900
                            : AppColors.softBgBottom,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(32),
                        ),
                      ),
                      child: SafeArea(
                        top: false,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 460),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                22,
                                24,
                                22,
                                12,
                              ),
                              child: FadeSlideIn(
                                offset: 28,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      title,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 23,
                                        fontWeight: FontWeight.w800,
                                        color: ink,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      subtitle,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        color: muted,
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    ...children,
                                    const Spacer(),
                                    const SizedBox(height: 14),
                                    footer,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Phần đầu màu xanh: mascot, tên app và các biểu tượng bay lên xuống.
class _Hero extends StatefulWidget {
  final bool showBack;
  const _Hero({required this.showBack});

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _floaty({
    required double top,
    double? left,
    double? right,
    required double size,
    required FaIconData icon,
    required double phase,
  }) {
    final reduce = MediaQuery.of(context).disableAnimations;
    return Positioned(
      top: top,
      left: left,
      right: right,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) => Transform.translate(
          offset: Offset(
            0,
            reduce ? 0 : math.sin((_c.value + phase) * 2 * math.pi) * 7,
          ),
          child: child,
        ),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.white.withValues(alpha: 0.92),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: AppIcon(icon, size: size * 0.45, color: AppColors.royal),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    return SizedBox(
      height: 272 + topPad,
      width: double.infinity,
      child: Stack(
        children: [
          _floaty(
            top: topPad + 52,
            left: 34,
            size: 46,
            icon: AppIcons.heart,
            phase: 0,
          ),
          _floaty(
            top: topPad + 34,
            right: 44,
            size: 38,
            icon: AppIcons.notifications,
            phase: 0.35,
          ),
          _floaty(
            top: topPad + 150,
            right: 26,
            size: 44,
            icon: AppIcons.location,
            phase: 0.7,
          ),
          _floaty(
            top: topPad + 160,
            left: 22,
            size: 34,
            icon: AppIcons.phone,
            phase: 0.55,
          ),
          Positioned.fill(
            top: topPad + 14,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const LivelyMascot(height: 138, glow: false),
                Text(
                  Localization.translate('appName'),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  Localization.translate('brandSlogan'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: AppColors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  Localization.translate('homeTagline'),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          if (widget.showBack)
            Positioned(
              top: topPad + 4,
              left: 6,
              child: IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.maybePop(context),
                icon: const AppIcon(
                  AppIcons.back,
                  size: 20,
                  color: AppColors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Ô nhập của form đăng nhập/đăng ký: nhãn phía trên, icon trong vòng tròn; [isPassword]
/// thì che chữ và có nút mắt để hiện.
class AuthField extends StatefulWidget {
  final String label;
  final FaIconData icon;
  final TextEditingController controller;
  final bool isPassword;
  final TextInputType? keyboardType;
  final int maxLength;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;

  const AuthField({
    super.key,
    required this.label,
    required this.icon,
    required this.controller,
    this.isPassword = false,
    this.keyboardType,
    this.maxLength = 64,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
  });

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  bool _show = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.primary : AppColors.royal;
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: c, width: w),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text(
              widget.label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.white : AppColors.ink900,
              ),
            ),
          ),
          TextField(
            controller: widget.controller,
            obscureText: widget.isPassword && !_show,
            maxLength: widget.maxLength,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            onSubmitted: widget.onSubmitted,
            style: TextStyle(
              fontSize: 15.5,
              color: isDark ? AppColors.white : AppColors.ink900,
            ),
            decoration: InputDecoration(
              counterText: '',
              filled: true,
              fillColor: isDark ? AppColors.ink800 : AppColors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 16),
              prefixIcon: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.ink700 : AppColors.royalSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: AppIcon(widget.icon, size: 15, color: accent),
                  ),
                ),
              ),
              suffixIcon: widget.isPassword
                  ? IconButton(
                      tooltip: Localization.translate(
                        _show ? 'authHidePass' : 'authShowPass',
                      ),
                      onPressed: () => setState(() => _show = !_show),
                      icon: AppIcon(
                        _show ? AppIcons.eyeOff : AppIcons.eye,
                        size: 17,
                        color: AppColors.ink500,
                      ),
                    )
                  : null,
              border: border(isDark ? AppColors.ink700 : AppColors.softLine),
              enabledBorder: border(
                isDark ? AppColors.ink700 : AppColors.softLine,
              ),
              focusedBorder: border(accent, 1.8),
            ),
          ),
        ],
      ),
    );
  }
}

/// Nút chính dạng viên thuốc; [loading] thì hiện vòng quay và khoá bấm.
class AuthButton extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback onPressed;

  const AuthButton({
    super.key,
    required this.label,
    required this.loading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 52,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: isDark ? AppColors.primary : AppColors.royal,
          foregroundColor: isDark ? AppColors.onPrimary : AppColors.white,
          shape: const StadiumBorder(),
        ),
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: AppColors.white,
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }
}

/// Dòng chuyển màn ở đáy: "Chưa có tài khoản? Đăng ký ngay".
class AuthSwitchLine extends StatelessWidget {
  final String question;
  final String action;
  final VoidCallback onTap;

  const AuthSwitchLine({
    super.key,
    required this.question,
    required this.action,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          question,
          style: TextStyle(
            fontSize: 14.5,
            color: isDark ? AppColors.ink300 : AppColors.ink700,
          ),
        ),
        TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            foregroundColor: isDark ? AppColors.primary : AppColors.royal,
          ),
          child: Text(
            action,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}
