import '../../device/widgets/qr_scan_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/l10n/localization.dart';
import '../../../theme/app_icons.dart';
import '../../../theme/app_colors.dart';
import '../../../ui/common/app_icon.dart';

/// Tên, mã thiết bị đeo và tuổi của người thân (kèm kiểm tra dữ liệu).
class RelativeInfoCard extends StatelessWidget {
  final TextEditingController nameController;
  final TextEditingController deviceController;
  final TextEditingController ageController;

  const RelativeInfoCard({
    super.key,
    required this.nameController,
    required this.deviceController,
    required this.ageController,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.ink800 : Colors.white;

    return Card(
      elevation: 1,
      color: cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: nameController,
              textCapitalization: TextCapitalization.words,
              maxLength: 50,
              decoration: const InputDecoration(
                counterText: '', // vẫn giới hạn ký tự, chỉ ẩn bộ đếm
                labelText: 'Tên người cao tuổi',
                prefixIcon: AppIcon(AppIcons.user, size: 18),
              ),
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isEmpty) return 'Vui lòng nhập tên';
                if (t.length < 2) {
                  return 'Tên phải có ít nhất 2 ký tự';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: deviceController,
              maxLength: 30,
              decoration: InputDecoration(
                counterText: '', // vẫn giới hạn ký tự, chỉ ẩn bộ đếm
                labelText: 'Mã/Tên thiết bị đeo',
                prefixIcon: const AppIcon(AppIcons.wearable, size: 18),
                suffixIcon: QrScanButton(controller: deviceController),
              ),
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isEmpty) return 'Vui lòng nhập mã thiết bị';
                if (t.length < 3) {
                  return 'Mã thiết bị phải có ít nhất 3 ký tự';
                }
                if (!RegExp(r'^[A-Za-z0-9_\-]+$').hasMatch(t)) {
                  return 'Mã thiết bị chỉ chứa chữ, số, gạch ngang hoặc gạch dưới';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: ageController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 3,
              decoration: InputDecoration(
                counterText: '', // vẫn giới hạn ký tự, chỉ ẩn bộ đếm
                labelText: '${Localization.translate('age')} (tùy chọn)',
                prefixIcon: const AppIcon(AppIcons.birthday, size: 18),
              ),
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isEmpty) return null;
                final age = int.tryParse(t);
                if (age == null || age < 40 || age > 130) {
                  return 'Tuổi phải từ 40 đến 130';
                }
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }
}
