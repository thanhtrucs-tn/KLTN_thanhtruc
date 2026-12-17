import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kltn_thanhtruc/core/l10n/localization.dart';
import 'package:kltn_thanhtruc/features/onboarding/tour_controller.dart';
import 'package:kltn_thanhtruc/features/onboarding/tour_keys.dart';
import 'package:kltn_thanhtruc/features/onboarding/tour_overlay.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester) async {
    Localization.currentLanguage = 'vi';
    await tester.pumpWidget(
      MaterialApp(
        home: Stack(
          fit: StackFit.expand,
          children: [
            Scaffold(
              body: Center(
                // Tài khoản chưa có người thân: bước "thêm người thân" áp dụng.
                child: FilledButton(
                  key: TourKeys.addRelative,
                  onPressed: () {},
                  child: const Text('Thêm người thân đầu tiên'),
                ),
              ),
            ),
            const TourOverlay(),
          ],
        ),
      ),
    );
  }

  tearDown(() {
    TourController.instance.finish();
  });

  testWidgets('chưa chạy thì không hiện gì', (tester) async {
    await pumpApp(tester);
    expect(find.text('Chào mừng đến SOS Care'), findsNothing);
    expect(TourController.instance.active, isFalse);
  });

  testWidgets(
    'bước giới thiệu hiện đủ chữ, chạy tới bước chỉ nút thật rồi bỏ qua',
    (tester) async {
      await pumpApp(tester);

      TourController.instance.start();
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text('Chào mừng đến SOS Care'), findsOneWidget);
      expect(find.text('Bắt đầu'), findsOneWidget);
      // Bước giới thiệu không có "Quay lại" (là bước đầu), nhưng có "Bỏ qua".
      expect(find.text('Quay lại'), findsNothing);
      expect(find.text('Bỏ qua'), findsOneWidget);

      await tester.tap(find.text('Bắt đầu'));
      // Chờ con trỏ đo vị trí nút (có chờ nút đứng yên) rồi hiện bong bóng.
      await tester.pump(const Duration(milliseconds: 2500));
      expect(find.text('Bắt đầu bằng người thân'), findsOneWidget);
      expect(TourController.instance.hole, isNotNull);
      // Bước này cho bấm thật vào nút nên nút chính đổi thành "Để sau".
      expect(find.text('Để sau'), findsOneWidget);
      expect(find.text('Quay lại'), findsOneWidget);

      await tester.tap(find.text('Bỏ qua'));
      await tester.pump();
      expect(TourController.instance.active, isFalse);
      expect(find.text('Bắt đầu bằng người thân'), findsNothing);
    },
  );

  testWidgets('nút không tồn tại thì bước đó bị bỏ qua, không treo hướng dẫn', (
    tester,
  ) async {
    await pumpApp(tester);

    TourController.instance.start();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.tap(find.text('Bắt đầu'));
    await tester.pump(const Duration(milliseconds: 2500));
    // Bước "thêm người thân" -> Để sau -> các tab chưa dựng trong test nên lần lượt bị bỏ qua.
    await tester.tap(find.text('Để sau'));
    await tester.pump(const Duration(seconds: 30));
    // Cuối cùng dừng ở bước kết thúc (không có target), không bị kẹt ở bước thiếu nút.
    expect(find.text('Xong rồi'), findsOneWidget);
    expect(find.text('Bắt đầu dùng'), findsOneWidget);
    // Bước cuối không có "Bỏ qua".
    expect(find.text('Bỏ qua'), findsNothing);
  });
}
