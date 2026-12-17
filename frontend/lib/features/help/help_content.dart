/// Nội dung Sổ tay hướng dẫn: chỉ khai báo cấu trúc (chương, chủ đề, kiểu hình minh họa).
/// Chữ hiển thị nằm trong localization.dart, tra theo khoá sinh từ id (xem các getter bên dưới).
library;

/// Màu nhấn của chip/dòng trong hình minh họa.
enum HelpTone { ok, amber, red, gray }

/// Kiểu nút trong hình minh họa.
enum HelpButtonStyle { filled, ghost, danger }

enum HelpIllKind {
  button,
  form,
  chips,
  tiles,
  qr,
  tabs,
  rows,
  alert,
  confirmDialog,
  hint,
}

/// Một hình minh họa vẽ bằng widget. Mỗi kiểu dùng các trường khác nhau:
/// - [keys]: khoá chữ (đã có trong localization), - [values]: dữ liệu mẫu giữ nguyên,
/// - [tones]: màu từng chip/dòng, - [tab]: tab được nhấn (0..4).
class HelpIll {
  const HelpIll(
    this.kind, {
    this.keys = const [],
    this.values = const [],
    this.tones = const [],
    this.style = HelpButtonStyle.filled,
    this.tab = 0,
  });

  final HelpIllKind kind;
  final List<String> keys;
  final List<String> values;
  final List<HelpTone> tones;
  final HelpButtonStyle style;
  final int tab;
}

/// Một trang sách. Chữ lấy theo [HelpTopic.pageTitleKey] / [HelpTopic.pageBodyKey].
class HelpPage {
  const HelpPage(this.ill);
  final HelpIll ill;
}

class HelpTopic {
  const HelpTopic(this.id, this.pages);

  final String id;
  final List<HelpPage> pages;

  String get titleKey => 'help_${id}_title';
  String get descKey => 'help_${id}_desc';
  String pageTitleKey(int i) => 'help_${id}_${i + 1}_t';
  String pageBodyKey(int i) => 'help_${id}_${i + 1}_b';
}

class HelpChapter {
  const HelpChapter(this.id, this.topics);

  final String id;
  final List<HelpTopic> topics;

  String get titleKey => 'help_ch_$id';
}

abstract final class HelpContent {
  static const chapters = <HelpChapter>[
    HelpChapter('start', [
      HelpTopic('add', [
        HelpPage(HelpIll(HelpIllKind.button, keys: ['addFirstRelative'])),
        HelpPage(
          HelpIll(
            HelpIllKind.form,
            keys: ['help_ill_fullName', 'age'],
            values: ['Nguyễn Thị Lan', '78'],
          ),
        ),
        HelpPage(
          HelpIll(
            HelpIllKind.chips,
            keys: ['statusOffline'],
            tones: [HelpTone.gray],
          ),
        ),
      ]),
      HelpTopic('pair', [
        HelpPage(
          HelpIll(
            HelpIllKind.button,
            keys: ['qaDevice'],
            style: HelpButtonStyle.ghost,
          ),
        ),
        HelpPage(HelpIll(HelpIllKind.qr)),
        HelpPage(
          HelpIll(
            HelpIllKind.chips,
            keys: ['help_ill_online'],
            tones: [HelpTone.ok],
          ),
        ),
      ]),
    ]),
    HelpChapter('watch', [
      HelpTopic('status', [
        HelpPage(
          HelpIll(
            HelpIllKind.chips,
            keys: [
              'homeStatusSafe',
              'statusWarningText',
              'statusCriticalText',
              'statusOffline',
            ],
            tones: [HelpTone.ok, HelpTone.amber, HelpTone.red, HelpTone.gray],
          ),
        ),
        HelpPage(
          HelpIll(
            HelpIllKind.tiles,
            keys: ['battery', 'homeToday'],
            values: ['82%', '3.240'],
          ),
        ),
      ]),
      HelpTopic('homeLoc', [
        HelpPage(HelpIll(HelpIllKind.tabs, tab: 1)),
        HelpPage(
          HelpIll(
            HelpIllKind.button,
            keys: ['mapSetHomeNow'],
            style: HelpButtonStyle.ghost,
          ),
        ),
      ]),
      HelpTopic('history', [
        HelpPage(HelpIll(HelpIllKind.tabs, tab: 3)),
        HelpPage(
          HelpIll(
            HelpIllKind.rows,
            keys: [
              'help_ill_rowSos',
              'help_ill_rowBattery',
              'help_ill_rowDone',
            ],
            tones: [HelpTone.red, HelpTone.amber, HelpTone.gray],
          ),
        ),
      ]),
    ]),
    HelpChapter('sos', [
      HelpTopic('confirm', [
        HelpPage(HelpIll(HelpIllKind.alert)),
        HelpPage(
          HelpIll(
            HelpIllKind.rows,
            keys: ['help_ill_rowSos'],
            tones: [HelpTone.red],
          ),
        ),
        HelpPage(HelpIll(HelpIllKind.button, keys: ['confirmAlert'])),
      ]),
      HelpTopic('remote', [
        HelpPage(
          HelpIll(
            HelpIllKind.button,
            keys: ['qaSos'],
            style: HelpButtonStyle.danger,
          ),
        ),
        HelpPage(HelpIll(HelpIllKind.confirmDialog)),
      ]),
      HelpTopic('contacts', [
        HelpPage(
          HelpIll(
            HelpIllKind.button,
            keys: ['homeViewDetail'],
            style: HelpButtonStyle.ghost,
          ),
        ),
        HelpPage(
          HelpIll(
            HelpIllKind.form,
            keys: ['contactName', 'help_ill_phone'],
            values: ['Chị Hai', '0912345678'],
          ),
        ),
      ]),
      HelpTopic('chat', [
        HelpPage(
          HelpIll(
            HelpIllKind.button,
            keys: ['qaChat'],
            style: HelpButtonStyle.ghost,
          ),
        ),
        HelpPage(HelpIll(HelpIllKind.hint, keys: ['help_ill_call115'])),
      ]),
    ]),
  ];

  static List<HelpTopic> get all => [for (final c in chapters) ...c.topics];

  static HelpTopic? byId(String id) {
    for (final t in all) {
      if (t.id == id) return t;
    }
    return null;
  }
}
