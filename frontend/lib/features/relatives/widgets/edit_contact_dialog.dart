import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/models/emergency_contact_model.dart';
import '../../../core/l10n/localization.dart';
import '../../../theme/app_icons.dart';
import '../../../ui/common/app_icon.dart';

/// Dialog thêm/sửa 1 liên hệ khẩn cấp. Trả về [EmergencyContactModel] qua pop;
/// null nếu huỷ.
class EditContactDialog extends StatefulWidget {
  final EmergencyContactModel? initial;

  const EditContactDialog({super.key, this.initial});

  @override
  State<EditContactDialog> createState() => _EditContactDialogState();
}

class _EditContactDialogState extends State<EditContactDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _relationshipController;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initial?.name ?? '');
    _phoneController = TextEditingController(text: widget.initial?.phone ?? '');
    _relationshipController = TextEditingController(
      text: widget.initial?.relationship ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _relationshipController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      EmergencyContactModel(
        name: _nameController.text.trim().replaceAll(RegExp(r'\s+'), ' '),
        phone: _phoneController.text.trim(),
        relationship: _relationshipController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        _isEdit
            ? Localization.translate('editInfo')
            : Localization.translate('addContactHint'),
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                maxLength: 30,
                autofocus: true,
                decoration: InputDecoration(
                  counterText: '', // vẫn giới hạn ký tự, chỉ ẩn bộ đếm
                  labelText: Localization.translate('contactName'),
                  prefixIcon: const AppIcon(AppIcons.badge, size: 18),
                ),
                validator: (v) {
                  final t = v?.trim() ?? '';
                  if (t.isEmpty) return 'Vui lòng nhập tên';
                  if (t.length < 2) return 'Tên phải có ít nhất 2 ký tự';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                maxLength: 10,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  counterText: '', // vẫn giới hạn ký tự, chỉ ẩn bộ đếm
                  labelText: 'Số điện thoại',
                  prefixIcon: AppIcon(AppIcons.phone, size: 18),
                ),
                validator: (v) {
                  final t = v?.trim() ?? '';
                  if (t.isEmpty) return 'Vui lòng nhập SĐT';
                  if (!RegExp(r'^[0-9]{10}$').hasMatch(t)) {
                    return Localization.translate('invalidPhone');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _relationshipController,
                textCapitalization: TextCapitalization.words,
                maxLength: 20,
                decoration: const InputDecoration(
                  counterText: '', // vẫn giới hạn ký tự, chỉ ẩn bộ đếm
                  labelText: 'Quan hệ (tùy chọn)',
                  hintText: 'VD: Con trai, Con gái, Bạn bè...',
                  prefixIcon: AppIcon(AppIcons.contacts, size: 18),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(Localization.translate('cancel')),
        ),
        ElevatedButton.icon(
          onPressed: _submit,
          icon: const AppIcon(AppIcons.check, size: 18),
          label: Text(Localization.translate('save')),
        ),
      ],
    );
  }
}
