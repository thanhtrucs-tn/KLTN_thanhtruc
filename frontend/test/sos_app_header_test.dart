import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kltn_thanhtruc/theme/theme.dart';
import 'package:kltn_thanhtruc/ui/layout/sos_app_header.dart';
import 'package:kltn_thanhtruc/ui/common/sos_logo.dart';

void main() {
  Widget host(SosAppHeader header) {
    return MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(appBar: header),
    );
  }

  testWidgets('hiển thị full logo và tiêu đề dài không tràn ở màn hẹp', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      host(
        const SosAppHeader(
          title: 'Trợ lý chăm sóc sức khỏe',
          showBackButton: true,
          actions: [SizedBox(width: 48)],
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(SosLogo), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('màn tab chính: logo 44px, thanh cao 64, không tràn ở màn hẹp', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const header = SosAppHeader(
      title: 'Trợ lý chăm sóc sức khỏe',
      prominentLogo: true,
      actions: [SizedBox(width: 48)],
    );
    await tester.pumpWidget(host(header));
    await tester.pump();

    expect(tester.getSize(find.byType(SosLogo)), const Size(44, 44));
    expect(header.preferredSize.height, 64);
    expect(tester.getSize(find.byType(AppBar)).height, 64);
    expect(tester.takeException(), isNull);
  });

  testWidgets('màn con giữ logo 32px và thanh 56 như cũ', (tester) async {
    const header = SosAppHeader(title: 'Chi tiết', showBackButton: true);
    await tester.pumpWidget(host(header));
    await tester.pump();

    expect(tester.getSize(find.byType(SosLogo)), const Size(32, 32));
    expect(header.preferredSize.height, kToolbarHeight);
  });

  testWidgets('có thể tắt logo khi cần tiêu đề rộng hơn', (tester) async {
    await tester.pumpWidget(
      host(
        const SosAppHeader(
          title: 'Theo dõi sức khỏe',
          subtitle: 'Nguyễn Thanh Trúc',
          showLogo: false,
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(SosLogo), findsNothing);
    expect(find.text('Theo dõi sức khỏe'), findsOneWidget);
  });
}
