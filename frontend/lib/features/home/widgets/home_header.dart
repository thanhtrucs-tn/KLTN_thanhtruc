import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../../core/state/app_state.dart';
import '../../../core/l10n/localization.dart';
import '../../../ui/avatar/profile_avatar.dart';
import '../../settings/profile_screen.dart';

/// Đầu trang: logo, tên app, khẩu hiệu và ảnh tài khoản (bấm để mở hồ sơ).
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key, required this.state, required this.muted});
  final AppState state;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    final profile = state.userProfile;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
      child: Row(
        children: [
          // Logo không khung (ảnh nền trong suốt) + tên app xanh đậm.
          Image.asset(
            'assets/logo/sos_care_mark.png',
            height: 46,
            fit: BoxFit.contain,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Localization.translate('appName'),
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? AppColors.primary
                        : AppColors.royal,
                    height: 1.1,
                  ),
                ),
                Text(
                  Localization.translate('brandSlogan'),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                    color: muted,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            ),
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ProfileAvatar(
                avatarUrl: profile.avatarUrl,
                avatarLocalPath: profile.avatarLocalPath,
                radius: 19,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
