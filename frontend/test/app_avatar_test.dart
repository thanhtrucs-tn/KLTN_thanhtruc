import 'dart:io';

import 'package:flutter/material.dart';
import 'package:kltn_thanhtruc/ui/avatar/app_avatar.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

// PNG 1x1 hợp lệ
const _png = <int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0xDA,
  0x63,
  0xFC,
  0xCF,
  0xC0,
  0xF0,
  0x1F,
  0x00,
  0x05,
  0x85,
  0x01,
  0x80,
  0x84,
  0xA9,
  0x8C,
  0x21,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
];

void main() {
  group('AppAvatar hiện avatar mặc định khi chưa có ảnh hợp lệ', () {
    final cases = <(String, String?, String?)>[
      ('không có gì', null, null),
      ('URL rỗng', '', ''),
      ('URL không hợp lệ', 'khong-phai-url', null),
      ('đường dẫn tương đối chưa ghép host', '/uploads/avatars/a.png', null),
      ('ảnh mẫu cũ của app', kLegacyAvatarPlaceholderUrl, null),
      ('ảnh mẫu cũ của tài khoản', kLegacyProfilePlaceholderUrl, null),
      ('file local không tồn tại', null, '/khong/ton/tai.png'),
    ];
    for (final (name, url, path) in cases) {
      testWidgets(name, (tester) async {
        await tester.pumpWidget(
          host(AppAvatar(imageUrl: url, localPath: path, radius: 30)),
        );
        expect(find.byType(DefaultAvatar), findsOneWidget);
        expect(find.byType(Image), findsNothing);
      });
    }

    testWidgets('URL mạng tải lỗi thì rơi về avatar mặc định', (tester) async {
      await tester.pumpWidget(
        host(
          const AppAvatar(imageUrl: 'http://localhost:1/loi.png', radius: 30),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump();
      expect(find.byType(DefaultAvatar), findsOneWidget);
    });
  });

  group('Ảnh hợp lệ không bị thay bằng avatar mặc định', () {
    testWidgets('ảnh local', (tester) async {
      final file = File('${Directory.systemTemp.path}/app_avatar_test.png')
        ..writeAsBytesSync(_png);
      await tester.pumpWidget(
        host(AppAvatar(localPath: file.path, radius: 30)),
      );
      expect(find.byType(Image), findsOneWidget);
      expect(find.byType(DefaultAvatar), findsNothing);
    });

    testWidgets('ảnh local được ưu tiên hơn URL', (tester) async {
      final file = File('${Directory.systemTemp.path}/app_avatar_test2.png')
        ..writeAsBytesSync(_png);
      await tester.pumpWidget(
        host(
          AppAvatar(
            localPath: file.path,
            imageUrl: 'https://example.com/a.png',
            radius: 30,
          ),
        ),
      );
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.image, isA<FileImage>());
    });

    testWidgets('URL http(s) hợp lệ dùng ảnh mạng', (tester) async {
      await tester.pumpWidget(
        host(
          const AppAvatar(imageUrl: 'https://example.com/a.png', radius: 30),
        ),
      );
      expect(find.byType(Image), findsOneWidget);
      expect(
        tester.widget<Image>(find.byType(Image)).image,
        isA<NetworkImage>(),
      );
    });
  });

  testWidgets('DefaultAvatar có kích thước 2 * radius ở nhiều cỡ', (
    tester,
  ) async {
    for (final r in [10.0, 24.0, 44.0, 70.0]) {
      await tester.pumpWidget(host(DefaultAvatar(radius: r)));
      expect(tester.getSize(find.byType(DefaultAvatar)), Size(r * 2, r * 2));
    }
  });
}
