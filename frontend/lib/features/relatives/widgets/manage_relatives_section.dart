import 'package:flutter/material.dart';
import '../../../core/models/elderly_model.dart';
import '../edit_relative_screen.dart';
import '../../../services/api/api_client.dart';
import '../../../core/state/app_state.dart';
import '../../../core/l10n/localization.dart';
import 'add_relative_dialog.dart';
import '../../../ui/avatar/avatar_picker.dart';
import 'delete_relative_confirmation_dialog.dart';
import 'elderly_avatar.dart';
import '../../settings/widgets/settings_section_card.dart';
import '../../../theme/app_icons.dart';
import '../../../theme/app_colors.dart';
import '../../../ui/common/app_icon.dart';

/// Section "Quản lý người thân" dùng chung trong SettingsScreen.
///
/// Hiển thị danh sách người thân đang giám sát, cho phép thêm mới và
/// xóa (nếu có quyền) qua icon thùng rác bên phải mỗi người thân.
class ManageRelativesSection extends StatelessWidget {
  final List<ElderlyModel> relatives;
  final bool canDelete;

  const ManageRelativesSection({
    super.key,
    required this.relatives,
    required this.canDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SettingsSectionCard(
      title: Localization.translate('manageRelatives'),
      children: [
        ...relatives.map((r) => _buildRelativeTile(context, r)),
        if (relatives.isNotEmpty) const Divider(height: 1),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.primary.withValues(alpha: 0.16)
                  : AppColors.royalSoft,
              shape: BoxShape.circle,
            ),
            child: AppIcon(
              AppIcons.userAdd,
              color: isDark ? AppColors.primary : AppColors.royal,
              size: 18,
            ),
          ),
          title: Text(
            Localization.translate('add'),
            style: TextStyle(
              color: isDark ? AppColors.primary : AppColors.royal,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          trailing: AppIcon(
            AppIcons.add,
            color: isDark ? AppColors.primary : AppColors.royal,
          ),
          onTap: () => AddRelativeDialog.show(context),
        ),
      ],
    );
  }

  Widget _buildRelativeTile(BuildContext context, ElderlyModel r) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final statusColor = r.isOffline
        ? AppColors.ink500
        : (r.status == 'critical'
              ? AppColors.danger
              : (r.status == 'warning' ? AppColors.amber : AppColors.ok));

    return ListTile(
      contentPadding: const EdgeInsets.only(
        left: 16,
        right: 4,
        top: 4,
        bottom: 4,
      ),
      leading: Stack(
        alignment: Alignment.bottomRight,
        children: [
          ElderlyAvatar(
            elderly: r,
            radius: 20,
            onTap: () => _showAvatarPicker(context, r),
          ),
          // Biểu tượng camera — bấm vào cũng kích hoạt đổi ảnh đại diện.
          GestureDetector(
            onTap: () => _showAvatarPicker(context, r),
            child: Tooltip(
              message: Localization.translate('changeAvatar'),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: const AppIcon(
                  AppIcons.camera,
                  color: AppColors.onPrimary,
                  size: 10,
                ),
              ),
            ),
          ),
        ],
      ),
      title: Text(
        r.name,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
      ),
      subtitle: Text(
        '${r.wearableDevice} • Pin ${r.battery}%',
        style: const TextStyle(fontSize: 13),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: AppIcon(
              AppIcons.edit,
              color: isDark ? AppColors.ink300 : AppColors.ink600,
              size: 18,
            ),
            tooltip: Localization.translate('editInfo'),
            onPressed: () => EditRelativeScreen.open(context, r.id),
          ),
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: statusColor,
              shape: BoxShape.circle,
            ),
          ),
          if (canDelete)
            IconButton(
              icon: AppIcon(
                AppIcons.delete,
                color: AppColors.dangerText(isDark),
                size: 18,
              ),
              tooltip: Localization.translate('deleteRelative'),
              onPressed: () =>
                  DeleteRelativeConfirmationDialog.show(context, r),
            ),
        ],
      ),
    );
  }

  /// Mở dialog cho phép chọn ảnh đại diện mới cho người thân, rồi upload lên
  /// server. Người dùng bấm avatar hoặc biểu tượng camera để kích hoạt.
  Future<void> _showAvatarPicker(BuildContext context, ElderlyModel r) async {
    final newPath = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${Localization.translate('changeAvatar')} ${r.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AvatarPicker(
              avatarUrl: r.avatar,
              avatarLocalPath: r.avatarLocalPath,
              radius: 56,
              onPicked: (path) => Navigator.of(context).pop(path),
            ),
            const SizedBox(height: 12),
            Text(
              Localization.translate('tapAvatarToPickFromGallery'),
              style: const TextStyle(fontSize: 13, color: AppColors.ink500),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(Localization.translate('cancel')),
          ),
        ],
      ),
    );

    if (newPath == null || newPath.isEmpty || !context.mounted) return;
    await _uploadAvatar(context, r, newPath);
  }

  /// Upload ảnh đại diện mới lên server. Hiện dialog tiến trình khi upload,
  /// khi xong cập nhật UI; lỗi mạng/server hiển thị snackbar và giữ ảnh cũ.
  Future<void> _uploadAvatar(
    BuildContext context,
    ElderlyModel r,
    String path,
  ) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 16),
              Flexible(child: Text(Localization.translate('uploadingAvatar'))),
            ],
          ),
        ),
      ),
    );

    var ok = false;
    String? error;
    try {
      ok = await AppState().updateElderlyAvatar(r.id, path);
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Không kết nối được tới máy chủ';
    }

    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop(); // đóng dialog tiến trình
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ??
              (ok
                  ? Localization.translate('avatarUpdated')
                  : Localization.translate('changeAvatar')),
        ),
        backgroundColor: error != null || !ok
            ? AppColors.danger
            : AppColors.successDeep,
      ),
    );
  }
}
