import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kltn_thanhtruc/core/l10n/localization.dart';
import 'package:kltn_thanhtruc/features/help/help_content.dart';
import 'package:kltn_thanhtruc/features/help/help_screen.dart';
import 'package:kltn_thanhtruc/features/help/help_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Hình minh họa có nhịp phồng lặp vô hạn nên không dùng pumpAndSettle được.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Localization.currentLanguage = 'vi';
  });

  test('mọi khoá chữ của sổ tay đều có bản tiếng Việt và tiếng Anh', () {
    for (final lang in ['vi', 'en']) {
      Localization.currentLanguage = lang;
      String need(String key) {
        final v = Localization.translate(key);
        expect(v, isNot(key), reason: '[$lang] thiếu khoá $key');
        return v;
      }

      for (final c in HelpContent.chapters) {
        need(c.titleKey);
        for (final t in c.topics) {
          need(t.titleKey);
          need(t.descKey);
          for (var i = 0; i < t.pages.length; i++) {
            need(t.pageTitleKey(i));
            need(t.pageBodyKey(i));
            for (final k in t.pages[i].ill.keys) {
              need(k);
            }
          }
        }
      }
    }
  });

  test('id chủ đề không trùng nhau', () {
    final ids = HelpContent.all.map((t) => t.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  test('HelpStorage nhớ chủ đề đã xem theo từng tài khoản', () async {
    await HelpStorage.markRead('a@x.com', 'add');
    expect(await HelpStorage.readIds('a@x.com'), {'add'});
    expect(await HelpStorage.readIds('b@x.com'), isEmpty);
  });

  testWidgets(
    'mục lục hiện đủ chương, tìm kiếm lọc đúng và báo khi không khớp',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: HelpScreen()));
      await tester.pump();

      expect(find.text('Sổ tay hướng dẫn'), findsOneWidget);
      expect(find.text('BẮT ĐẦU'), findsOneWidget);
      expect(find.text('Ghép hộp SOS bằng QR'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'QR');
      await tester.pump();
      expect(find.text('Ghép hộp SOS bằng QR'), findsOneWidget);
      expect(find.text('Thêm người thân'), findsNothing);

      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.pump();
      expect(find.textContaining('Không có chủ đề nào khớp'), findsOneWidget);
    },
  );

  testWidgets('lật sách tới trang cuối rồi bấm Xong thì chủ đề thành Đã xem', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HelpScreen()));
    await tester.pump();
    expect(find.text('Đã xem'), findsNothing);

    await tester.tap(find.text('Thêm người thân'));
    await settle(tester);
    expect(find.text('Trang 1 / 3'), findsOneWidget);
    expect(find.text('Quay lại'), findsOneWidget);

    await tester.tap(find.text('Tiếp'));
    await settle(tester);
    expect(find.text('Trang 2 / 3'), findsOneWidget);
    await tester.tap(find.text('Tiếp'));
    await settle(tester);
    expect(find.text('Trang 3 / 3'), findsOneWidget);

    await tester.tap(find.text('Xong'));
    await settle(tester);
    expect(find.text('Sổ tay hướng dẫn'), findsOneWidget);
    expect(find.text('Đã xem'), findsOneWidget);
  });
}
