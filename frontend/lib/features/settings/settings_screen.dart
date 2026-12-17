import 'package:flutter/material.dart';
import '../../services/realtime/device_event_service.dart';
import '../../core/state/app_state.dart';
import '../../core/l10n/localization.dart';
import '../../ui/common/motion.dart';
import '../../ui/layout/soft_background.dart';
import '../../ui/cards/soft_card.dart';
import 'widgets/settings_section_card.dart';
import '../../ui/avatar/profile_avatar.dart';
import '../relatives/widgets/manage_relatives_section.dart';
import '../auth/login_screen.dart';
import 'profile_screen.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_colors.dart';
import '../../ui/common/app_icon.dart';
import '../help/help_screen.dart';
import '../onboarding/tour_keys.dart';

/// Màn hình Cài đặt & Quản lý Tài khoản (Gộp từ 2 màn cũ)
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _logout(BuildContext context) async {
    final navigator = Navigator.of(context);
    await AppState().logout();
    DeviceEventService().reauthenticate(null);
    // Đảm bảo Navigator còn khả dụng và có route để pop.
    if (!navigator.mounted) return;
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  String _languageDisplayName(String code) {
    switch (code) {
      case 'en':
        return Localization.translate('english');
      case 'vi':
      default:
        return Localization.translate('vietnamese');
    }
  }

  Future<void> _showLanguagePicker(
    BuildContext context,
    AppState state,
    String currentCode,
  ) async {
    final selected = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(Localization.translate('selectLanguage')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildLanguageOption(context, 'vi', currentCode),
              _buildLanguageOption(context, 'en', currentCode),
            ],
          ),
        );
      },
    );

    if (selected != null && selected != currentCode) {
      await state.toggleLanguage(selected);
    }
  }

  Widget _buildLanguageOption(
    BuildContext context,
    String code,
    String currentCode,
  ) {
    final isSelected = code == currentCode;
    return ListTile(
      title: Text(_languageDisplayName(code)),
      trailing: isSelected
          ? AppIcon(
              AppIcons.check,
              size: 18,
              color: AppColors.primaryText(
                Theme.of(context).brightness == Brightness.dark,
              ),
            )
          : null,
      onTap: () => Navigator.of(context).pop(code),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return AnimatedBuilder(
      animation: state,
      builder: (context, child) {
        final settings = state.settings;
        final profile = state.userProfile;

        final ink = isDark ? AppColors.white : AppColors.ink900;
        final switchTrack = isDark ? AppColors.primary : AppColors.royal;
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: SoftBackground(
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        Localization.translate('settings'),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 1. PHẦN THÔNG TIN TÀI KHOẢN
                          FadeSlideIn(
                            child: SoftCard(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const ProfileScreen(),
                                ),
                              ),
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  ProfileAvatar(
                                    avatarUrl: profile.avatarUrl,
                                    avatarLocalPath: profile.avatarLocalPath,
                                    radius: 30,
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          profile.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 19,
                                            fontWeight: FontWeight.w700,
                                            color: ink,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          profile.email,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            color: isDark
                                                ? AppColors.ink300
                                                : AppColors.ink700,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isDark
                                                ? AppColors.ink700
                                                : AppColors.royalSoft,
                                            borderRadius: BorderRadius.circular(
                                              99,
                                            ),
                                          ),
                                          child: Text(
                                            'Người giám sát',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: isDark
                                                  ? AppColors.primary
                                                  : AppColors.royal,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  AppIcon(
                                    AppIcons.chevronRight,
                                    size: 14,
                                    color: isDark
                                        ? AppColors.ink400
                                        : AppColors.ink500,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // 2. DANH SÁCH NGƯỜI THÂN ĐANG GIÁM SÁT
                          ManageRelativesSection(
                            relatives: state.relatives,
                            canDelete: true,
                          ),
                          const SizedBox(height: 16),

                          // 3. CÀI ĐẶT HỆ THỐNG
                          SettingsSectionCard(
                            title: Localization.translate('generalSettings'),
                            children: [
                              ListTile(
                                title: Text(
                                  Localization.translate('language'),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _languageDisplayName(
                                        settings.languageCode,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        color: AppColors.ink500,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const AppIcon(
                                      AppIcons.chevronRight,
                                      size: 16,
                                      color: AppColors.ink500,
                                    ),
                                  ],
                                ),
                                onTap: () => _showLanguagePicker(
                                  context,
                                  state,
                                  settings.languageCode,
                                ),
                              ),
                              const Divider(height: 1),
                              ListTile(
                                title: Text(
                                  Localization.translate('darkMode'),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                trailing: Switch(
                                  value: settings.isDarkMode,
                                  activeTrackColor: switchTrack,
                                  onChanged: (v) => state.toggleDarkMode(v),
                                ),
                              ),
                              const Divider(height: 1),
                              ListTile(
                                title: Text(
                                  Localization.translate('soundAlert'),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                trailing: Switch(
                                  value: settings.isSoundAlertEnabled,
                                  activeTrackColor: switchTrack,
                                  onChanged: (v) => state.updateSettings(
                                    settings.copyWith(isSoundAlertEnabled: v),
                                  ),
                                ),
                              ),
                              const Divider(height: 1),
                              ListTile(
                                title: Text(
                                  Localization.translate('autoCall'),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                subtitle: Text(
                                  '${settings.autoCallTimeoutSeconds}s',
                                  style: const TextStyle(fontSize: 13),
                                ),
                                trailing: Switch(
                                  value: settings.isAutoCallEnabled,
                                  activeTrackColor: switchTrack,
                                  onChanged: (v) => state.updateSettings(
                                    settings.copyWith(isAutoCallEnabled: v),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // TRỢ GIÚP: mở Sổ tay (có nút chạy lại hướng dẫn con trỏ).
                          // Đây là việc mở một màn, không phải cài đặt, nên tách thành nhóm riêng.
                          SettingsSectionCard(
                            title: Localization.translate('helpGroup'),
                            children: [
                              ListTile(
                                key: TourKeys.guideRow,
                                title: Text(
                                  Localization.translate('helpRowTitle'),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                subtitle: Text(
                                  Localization.translate('helpRowSub'),
                                  style: const TextStyle(fontSize: 13),
                                ),
                                trailing: const AppIcon(
                                  AppIcons.chevronRight,
                                  size: 16,
                                  color: AppColors.ink500,
                                ),
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const HelpScreen(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // 4. THÔNG TIN & ĐĂNG XUẤT
                          SettingsSectionCard(
                            children: [
                              ListTile(
                                title: Text(
                                  Localization.translate('version'),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                trailing: const Text(
                                  '13.0.0',
                                  style: TextStyle(
                                    color: AppColors.ink500,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const Divider(height: 1),
                              ListTile(
                                title: Text(
                                  Localization.translate('logout'),
                                  style: TextStyle(
                                    color: AppColors.dangerText(isDark),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                onTap: () => _logout(context),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
