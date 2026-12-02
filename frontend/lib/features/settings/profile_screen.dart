import 'package:flutter/material.dart';
import '../../services/realtime/device_event_service.dart';
import '../../core/state/app_state.dart';
import '../../core/l10n/localization.dart';
import '../../ui/layout/sos_app_header.dart';
import '../../ui/avatar/avatar_picker.dart';
import 'widgets/user_profile_dialogs.dart';
import '../auth/login_screen.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_colors.dart';
import '../../ui/common/app_icon.dart';

/// Màu cho biểu tượng trên màn Thông tin cá nhân: teal (màu thông tin tài khoản),
/// đậm trên nền sáng và sáng hơn trên nền tối để luôn đủ tương phản.
Color _iconColorOf(BuildContext context) =>
    AppColors.secondaryText(Theme.of(context).brightness == Brightness.dark);

/// Màu chữ chính: gần đen ở chế độ sáng, trắng ở chế độ tối.
Color _textColorOf(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? Colors.white
    : AppColors.ink800;

/// Màn hình Thông tin cá nhân của người giám sát.
/// Mỗi mục (avatar / tên / email / SĐT) sửa riêng qua dialog single-field.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    await AppState().logout();
    DeviceEventService().reauthenticate(null);
    if (!context.mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Future<void> _onAvatarPicked(
    BuildContext context,
    AppState state,
    String path,
  ) async {
    final ok = await state.updateUserAvatar(path);
    if (!context.mounted) return;
    showProfileUpdateResult(
      context,
      ok,
      successMessage: 'Đã cập nhật ảnh đại diện',
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final state = AppState();

    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final profile = state.userProfile;
        return Scaffold(
          appBar: SosAppHeader(
            title: Localization.translate('profile'),
            showBackButton: true,
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header: avatar (bấm để sửa ảnh) + tên + email + role
                _buildHeaderCard(context, state, profile, isDark),
                const SizedBox(height: 16),

                // Thông tin chi tiết — 3 dòng có thể sửa
                _buildInfoSection(context, state, profile, isDark),
                const SizedBox(height: 16),

                // Tài khoản & đăng xuất
                _buildAccountSection(context, isDark),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeaderCard(
    BuildContext context,
    AppState state,
    profile,
    bool isDark,
  ) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: isDark ? AppColors.ink800 : AppColors.ink200),
      ),
      color: isDark ? AppColors.ink800 : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Avatar có icon camera nhỏ → bấm để chọn ảnh từ thư viện
            AvatarPicker(
              avatarUrl: profile.avatarUrl,
              avatarLocalPath: profile.avatarLocalPath,
              onPicked: (path) => _onAvatarPicked(context, state, path),
            ),
            const SizedBox(height: 12),
            // Tên — bấm để sửa tên
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => runEditName(context, state),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        profile.name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: _textColorOf(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AppIcon(
                      AppIcons.edit,
                      size: 18,
                      color: _iconColorOf(context),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              profile.email,
              style: TextStyle(
                fontSize: 14,
                color: isDark ? AppColors.ink400 : AppColors.ink500,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _iconColorOf(context).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'Người giám sát',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: _iconColorOf(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoSection(
    BuildContext context,
    AppState state,
    profile,
    bool isDark,
  ) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: isDark ? AppColors.ink800 : AppColors.ink200),
      ),
      color: isDark ? AppColors.ink800 : Colors.white,
      child: Column(
        children: [
          // Email — khóa đăng nhập, không sửa được
          _ReadOnlyInfoTile(
            icon: AppIcons.email,
            color: _iconColorOf(context),
            label: 'Email',
            value: profile.email,
          ),
          const Divider(height: 1),
          // SĐT — bấm để sửa SĐT (hiển thị kèm tên tài khoản để biết SĐT này của ai)
          _EditableInfoTile(
            icon: AppIcons.phone,
            color: _iconColorOf(context),
            label: 'Số điện thoại',
            value: profile.phone.isEmpty
                ? ''
                : '${profile.name} • ${profile.phone}',
            onEdit: () => runEditPhone(context, state),
          ),
          const Divider(height: 1),
          // Dòng cố định — không cho sửa
          _ReadOnlyInfoTile(
            icon: AppIcons.health,
            color: _iconColorOf(context),
            label: 'Đang giám sát',
            value: '${state.relatives.length} người thân',
          ),
        ],
      ),
    );
  }

  Widget _buildAccountSection(BuildContext context, bool isDark) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: isDark ? AppColors.ink800 : AppColors.ink200),
      ),
      color: isDark ? AppColors.ink800 : Colors.white,
      child: Column(
        children: [
          ListTile(
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _iconColorOf(context).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: AppIcon(
                AppIcons.settings,
                color: _iconColorOf(context),
                size: 18,
              ),
            ),
            title: const Text(
              'Cài đặt',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            trailing: const AppIcon(AppIcons.chevronRight, size: 16),
            onTap: () {
              // Về thẳng tab Cài đặt (giữ thanh điều hướng) thay vì mở đè một bản Cài đặt không có đường về.
              Navigator.popUntil(context, (route) => route.isFirst);
              AppState().setNavIndex(4);
            },
          ),
          const Divider(height: 1),
          ListTile(
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _iconColorOf(context).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: AppIcon(
                AppIcons.logout,
                color: _iconColorOf(context),
                size: 18,
              ),
            ),
            title: Text(
              Localization.translate('logout'),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.dangerText(isDark),
              ),
            ),
            onTap: () => _logout(context),
          ),
        ],
      ),
    );
  }
}

/// Tile hiển thị 1 dòng thông tin có thể sửa: bấm vào → mở dialog sửa trường đó.
class _EditableInfoTile extends StatelessWidget {
  final FaIconData icon;
  final Color color;
  final String label;
  final String value;
  final Future<void> Function() onEdit;

  const _EditableInfoTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onEdit,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: AppIcon(icon, color: color, size: 18),
      ),
      title: Text(
        label,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13,
          color: Theme.of(context).brightness == Brightness.dark
              ? AppColors.ink400
              : AppColors.ink500,
        ),
      ),
      subtitle: Text(
        value,
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.bold,
          color: _textColorOf(context),
        ),
      ),
      trailing: AppIcon(AppIcons.edit, size: 18, color: _iconColorOf(context)),
    );
  }
}

/// Tile hiển thị 1 dòng thông tin cố định (không sửa được).
class _ReadOnlyInfoTile extends StatelessWidget {
  final FaIconData icon;
  final Color color;
  final String label;
  final String value;

  const _ReadOnlyInfoTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: AppIcon(icon, color: color, size: 18),
      ),
      title: Text(
        label,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13,
          color: Theme.of(context).brightness == Brightness.dark
              ? AppColors.ink400
              : AppColors.ink500,
        ),
      ),
      subtitle: Text(
        value,
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.bold,
          color: _textColorOf(context),
        ),
      ),
    );
  }
}
