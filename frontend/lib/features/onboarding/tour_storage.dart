import 'package:shared_preferences/shared_preferences.dart';

/// Nhớ tài khoản nào đã xem hướng dẫn, để chỉ tự chạy một lần.
/// Khoá theo tài khoản (email) nên đăng nhập tài khoản mới trên cùng máy vẫn được hướng dẫn.
abstract final class TourStorage {
  static String _key(String account) => 'onboarding_tour_done_$account';

  static Future<bool> isDone(String account) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_key(account)) ?? false;
  }

  static Future<void> markDone(String account) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key(account), true);
  }
}
