import 'package:flutter/material.dart';

/// Công tắc "chế độ thiết bị": khi bật, điện thoại đóng vai nút SOS vật lý
/// (nhấn nút nguồn 3 lần hoặc lắc mạnh, kể cả khi khóa màn hình).
class HardwareTriggerTile extends StatelessWidget {
  final bool isEnabled;

  /// Đang xin quyền / bật tắt service: khóa công tắc để không bấm hai lần.
  final bool isBusy;
  final ValueChanged<bool> onChanged;

  const HardwareTriggerTile({
    super.key,
    required this.isEnabled,
    required this.isBusy,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: SwitchListTile(
        title: const Text('Dùng điện thoại làm nút SOS'),
        subtitle: Text(
          isEnabled
              ? 'Nhấn nút nguồn 3 lần hoặc lắc mạnh để gửi SOS, kể cả khi khóa màn hình'
              : 'Tắt - chỉ gửi SOS bằng nút trên màn hình',
        ),
        value: isEnabled,
        onChanged: isBusy ? null : onChanged,
        secondary: Icon(
          isEnabled ? Icons.touch_app : Icons.touch_app_outlined,
          color: isEnabled ? Colors.red : Colors.grey,
        ),
      ),
    );
  }
}
