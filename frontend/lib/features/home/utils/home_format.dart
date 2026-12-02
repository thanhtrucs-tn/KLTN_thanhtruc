import '../../../core/l10n/localization.dart';

/// Vị trí các tab trong MainShell mà trang chủ chuyển tới.
abstract final class HomeTabs {
  static const int map = 1;
  static const int health = 2;
  static const int alerts = 3;
}

/// 12345 → "12.345".
String formatNumber(num n) {
  final s = n.round().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return buf.toString();
}

String _two(int n) => n.toString().padLeft(2, '0');

/// "09:24 30/11/2026".
String formatStamp(DateTime d) =>
    '${_two(d.hour)}:${_two(d.minute)} ${_two(d.day)}/${_two(d.month)}/${d.year}';

String formatAgo(DateTime d) {
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return Localization.translate('homeAgoJust');
  if (diff.inMinutes < 60) {
    return Localization.translate(
      'homeAgoMin',
    ).replaceAll('{n}', '${diff.inMinutes}');
  }
  if (diff.inHours < 24) {
    return Localization.translate(
      'homeAgoHour',
    ).replaceAll('{n}', '${diff.inHours}');
  }
  return Localization.translate(
    'homeAgoDay',
  ).replaceAll('{n}', '${diff.inDays}');
}
