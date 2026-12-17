import 'package:shared_preferences/shared_preferences.dart';

/// Nhớ chủ đề nào trong Sổ tay đã xem hết, để hiện nhãn "Đã xem".
/// Khoá theo tài khoản (giống TourStorage) nên mỗi tài khoản có tiến độ riêng trên cùng máy.
abstract final class HelpStorage {
  static String _key(String? account) => 'help_read_${account ?? 'guest'}';

  static Future<Set<String>> readIds(String? account) async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_key(account)) ?? const []).toSet();
  }

  static Future<void> markRead(String? account, String topicId) async {
    final prefs = await SharedPreferences.getInstance();
    final ids = (prefs.getStringList(_key(account)) ?? const []).toSet()
      ..add(topicId);
    await prefs.setStringList(_key(account), ids.toList());
  }
}
