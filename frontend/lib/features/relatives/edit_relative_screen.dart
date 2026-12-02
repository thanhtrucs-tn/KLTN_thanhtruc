import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../../core/models/elderly_model.dart';
import '../../core/models/emergency_contact_model.dart';
import '../../services/api/api_client.dart';
import '../../core/state/app_state.dart';
import '../../core/l10n/localization.dart';
import '../../ui/layout/sos_app_header.dart';
import '../map/set_home_screen.dart';
import '../../theme/app_colors.dart';
import 'widgets/edit_contact_dialog.dart';
import 'widgets/relative_avatar_card.dart';
import 'widgets/relative_info_card.dart';
import 'widgets/home_location_card.dart';
import 'widgets/emergency_contacts_card.dart';
import 'widgets/save_relative_button.dart';

/// Màn hình chỉnh sửa thông tin người thân (profile + vùng an toàn + danh bạ).
///
/// Sửa toàn bộ các trường của 1 người thân và lưu 1 lần qua
/// [AppState.updateElderly] (PUT /api/relatives/:id). Ảnh đại diện được upload
/// riêng ngay khi người dùng chọn ảnh mới.
class EditRelativeScreen extends StatefulWidget {
  final int elderlyId;

  const EditRelativeScreen({super.key, required this.elderlyId});

  /// Mở màn hình dưới dạng hàm tiện ích.
  static void open(BuildContext context, int elderlyId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EditRelativeScreen(elderlyId: elderlyId),
      ),
    );
  }

  @override
  State<EditRelativeScreen> createState() => _EditRelativeScreenState();
}

class _EditRelativeScreenState extends State<EditRelativeScreen> {
  final _formKey = GlobalKey<FormState>();
  // Không final: gán lại sau khi upload avatar để hiển thị ảnh mới.
  late ElderlyModel _relative;

  late final TextEditingController _nameController;
  late final TextEditingController _ageController;
  late final TextEditingController _deviceController;

  // Vị trí nhà (ghim trên bản đồ). (0, 0) = chưa đặt.
  late double _homeLat;
  late double _homeLng;
  late String _homeAddress;
  late List<String> _contacts;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _relative = AppState().relatives.firstWhere(
      (e) => e.id == widget.elderlyId,
    );
    _nameController = TextEditingController(text: _relative.name);
    _ageController = TextEditingController(
      text: _relative.age != null ? '${_relative.age}' : '',
    );
    _deviceController = TextEditingController(text: _relative.wearableDevice);
    _homeLat = _relative.safeZoneLat;
    _homeLng = _relative.safeZoneLng;
    _homeAddress = _relative.address;
    _contacts = List<String>.from(_relative.emergencyContacts);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _deviceController.dispose();
    super.dispose();
  }

  // --- Ảnh đại diện ---

  Future<void> _uploadAvatar(String path) async {
    if (_uploadingAvatar) return;
    _uploadingAvatar = true;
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
      ok = await AppState().updateElderlyAvatar(_relative.id, path);
      if (ok) {
        _relative = AppState().relatives.firstWhere(
          (e) => e.id == widget.elderlyId,
        );
      }
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Không kết nối được tới máy chủ';
    }

    if (!mounted) return;
    _uploadingAvatar = false;
    Navigator.of(context, rootNavigator: true).pop();
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? Localization.translate('avatarUpdated')),
        backgroundColor: error != null
            ? AppColors.danger
            : AppColors.successDeep,
      ),
    );
  }

  bool _uploadingAvatar = false;

  // --- Danh bạ khẩn cấp ---

  Future<void> _addContact() async {
    final model = await showDialog<EmergencyContactModel>(
      context: context,
      builder: (_) => EditContactDialog(),
    );
    if (model == null) return;
    setState(() => _contacts.add(model.toStorageString()));
  }

  Future<void> _editContact(int index) async {
    final current = EmergencyContactModel.fromStorageString(_contacts[index]);
    final model = await showDialog<EmergencyContactModel>(
      context: context,
      builder: (_) => EditContactDialog(initial: current),
    );
    if (model == null) return;
    setState(() => _contacts[index] = model.toStorageString());
  }

  Future<void> _removeContact(int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Xóa liên hệ khẩn cấp?'),
        content: Text(
          EmergencyContactModel.fromStorageString(_contacts[index]).name,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(Localization.translate('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _contacts.removeAt(index));
  }

  // --- Vị trí nhà ---

  bool get _hasHome => !(_homeLat == 0 && _homeLng == 0);

  Future<void> _pickHome() async {
    final current = AppState().relatives.firstWhere(
      (e) => e.id == widget.elderlyId,
    );
    final result = await SetHomeScreen.open(
      context,
      relativeName: _nameController.text.trim().isNotEmpty
          ? _nameController.text.trim()
          : _relative.name,
      initial: _hasHome ? LatLng(_homeLat, _homeLng) : null,
      currentLocation: current.hasLocation
          ? LatLng(current.latitude, current.longitude)
          : null,
    );
    if (result == null || !mounted) return;
    setState(() {
      _homeLat = result.lat;
      _homeLng = result.lng;
      if (result.address.isNotEmpty) _homeAddress = result.address;
    });
  }

  // --- Lưu ---

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_hasHome) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(Localization.translate('homeRequired')),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    final state = AppState();
    final base = state.relatives
        .where((e) => e.id == widget.elderlyId)
        .firstOrNull;
    if (base == null) {
      Navigator.pop(context);
      return;
    }
    final name = _nameController.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final device = _deviceController.text.trim();
    final age = int.tryParse(_ageController.text.trim());

    final updated = base.copyWith(
      name: name,
      age: age,
      clearAge: age == null, // ô tuổi để trống = xóa tuổi
      address: _homeAddress,
      wearableDevice: device,
      safeZoneLat: _homeLat,
      safeZoneLng: _homeLng,
      emergencyContacts: List<String>.from(_contacts),
    );

    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await state.updateElderly(updated);
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text('Đã lưu thông tin người thân: $name'),
          backgroundColor: AppColors.successDeep,
        ),
      );
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Lưu thất bại, vui lòng thử lại'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Con trỏ và tay nắm chọn chữ dùng màu nhấn của app (đủ tương phản trên nền sáng/tối).
    final accent = AppColors.primaryText(isDark);
    final baseTheme = Theme.of(context);
    return Theme(
      data: baseTheme.copyWith(
        textSelectionTheme: baseTheme.textSelectionTheme.copyWith(
          cursorColor: accent,
          selectionHandleColor: accent,
        ),
      ),
      child: Scaffold(
        appBar: SosAppHeader(
          title: _relative.name,
          subtitle: Localization.translate('editRelativeInfo'),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              RelativeAvatarCard(relative: _relative, onPicked: _uploadAvatar),
              const SizedBox(height: 16),
              RelativeInfoCard(
                nameController: _nameController,
                deviceController: _deviceController,
                ageController: _ageController,
              ),
              const SizedBox(height: 16),
              HomeLocationCard(
                lat: _homeLat,
                lng: _homeLng,
                address: _homeAddress,
                onPick: _saving ? null : _pickHome,
              ),
              const SizedBox(height: 16),
              EmergencyContactsCard(
                contacts: _contacts,
                onAdd: _addContact,
                onEdit: _editContact,
                onRemove: _removeContact,
              ),
              const SizedBox(height: 24),
              SaveRelativeButton(saving: _saving, onPressed: _save),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}
