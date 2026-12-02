import 'dart:io';

import 'package:flutter/material.dart';
import 'package:kltn_thanhtruc/theme/app_colors.dart';
import 'package:kltn_thanhtruc/theme/app_icons.dart';
import 'package:kltn_thanhtruc/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tỉ lệ tương phản WCAG giữa hai màu (đặc, không trong suốt).
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('Bảng màu chính thức', () {
    test(
      '5 màu gốc đúng bảng coolors.co/42cafd-66b3ba-8eb19d-f6efa6-f0d2d1',
      () {
        expect(AppColors.cyan, const Color(0xFF42CAFD));
        expect(AppColors.teal, const Color(0xFF66B3BA));
        expect(AppColors.sage, const Color(0xFF8EB19D));
        expect(AppColors.butter, const Color(0xFFF6EFA6));
        expect(AppColors.blush, const Color(0xFFF0D2D1));
      },
    );

    test('vai trò dùng đúng màu gốc', () {
      expect(AppColors.primary, AppColors.cyan);
      expect(AppColors.secondary, AppColors.teal);
      expect(AppColors.success, AppColors.sage);
      expect(AppColors.warning, AppColors.butter);
      expect(AppColors.dangerSoft, AppColors.blush);
    });
  });

  group('Độ tương phản chữ (WCAG AA: >= 4.5)', () {
    void atLeast(String name, Color fg, Color bg, [double min = 4.5]) {
      final c = contrast(fg, bg);
      expect(
        c,
        greaterThanOrEqualTo(min),
        reason: '$name: ${c.toStringAsFixed(2)}:1',
      );
    }

    test('chữ trên nền màu gốc', () {
      atLeast('onPrimary / primary', AppColors.onPrimary, AppColors.primary);
      atLeast(
        'onSecondary / secondary',
        AppColors.onSecondary,
        AppColors.secondary,
      );
      atLeast('onSuccess / success', AppColors.onSuccess, AppColors.success);
      atLeast('onWarning / warning', AppColors.onWarning, AppColors.warning);
      atLeast('onDanger / danger (SOS)', AppColors.onDanger, AppColors.danger);
    });

    test('chữ/icon đậm trên nền trắng và nền nhạt', () {
      for (final (name, fg) in [
        ('primaryDeep', AppColors.primaryDeep),
        ('secondaryDeep', AppColors.secondaryDeep),
        ('successDeep', AppColors.successDeep),
        ('warningDeep', AppColors.warningDeep),
        ('dangerDeep', AppColors.dangerDeep),
        ('danger', AppColors.danger),
        ('ink500 (chữ phụ)', AppColors.ink500),
      ]) {
        atLeast('$name / trắng', fg, Colors.white);
      }
      atLeast(
        'primaryDeep / primarySoft',
        AppColors.primaryDeep,
        AppColors.primarySoft,
      );
      atLeast(
        'secondaryDeep / secondarySoft',
        AppColors.secondaryDeep,
        AppColors.secondarySoft,
      );
      atLeast(
        'successDeep / successSoft',
        AppColors.successDeep,
        AppColors.successSoft,
      );
      atLeast('warningDeep / butter', AppColors.warningDeep, AppColors.butter);
      atLeast('dangerDeep / blush', AppColors.dangerDeep, AppColors.dangerSoft);
      atLeast(
        'trắng / successDeep (snackbar thành công)',
        Colors.white,
        AppColors.successDeep,
      );
      atLeast('trắng / dangerDeep', Colors.white, AppColors.dangerDeep);
    });

    test('chữ trên nền tối', () {
      for (final bg in [AppColors.ink900, AppColors.ink800]) {
        atLeast('primary / tối', AppColors.primary, bg);
        atLeast('sage / tối', AppColors.success, bg);
        atLeast('butter / tối', AppColors.butter, bg);
        atLeast('dangerOnDark / tối', AppColors.dangerOnDark, bg);
      }
      atLeast(
        'dangerOnDark / dangerNight',
        AppColors.dangerOnDark,
        AppColors.dangerNight,
      );
    });

    test('đối tượng đồ họa (chấm, viền) đạt 3:1 trên nền trắng', () {
      atLeast(
        'warningStrong / trắng',
        AppColors.warningStrong,
        Colors.white,
        3.0,
      );
      atLeast('danger / trắng', AppColors.danger, Colors.white, 3.0);
    });
  });

  group('Theme', () {
    test('nút chính dùng #42CAFD với chữ tối, ở cả sáng lẫn tối', () {
      for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
        expect(theme.colorScheme.primary, AppColors.primary);
        expect(
          contrast(theme.colorScheme.onPrimary, theme.colorScheme.primary),
          greaterThanOrEqualTo(4.5),
        );
        final style = theme.elevatedButtonTheme.style!;
        expect(style.backgroundColor!.resolve({}), AppColors.primary);
        expect(style.foregroundColor!.resolve({}), AppColors.onPrimary);
      }
    });

    test('lỗi/SOS dùng đỏ đậm, không dùng hồng pastel', () {
      final scheme = AppTheme.lightTheme.colorScheme;
      expect(scheme.error, AppColors.danger);
      expect(contrast(scheme.onError, scheme.error), greaterThanOrEqualTo(4.5));
    });
  });

  group('Icon Font Awesome', () {
    test('mọi icon trong AppIcons dùng kiểu Solid (cùng độ dày nét)', () {
      // Gói font_awesome_flutter 11 trả kiểu Regular (viền) cho nhiều tên không có tiền tố,
      // nên kiểm tra thực tế qua họ font của từng icon.
      final icons = <FaIconData>[
        AppIcons.home,
        AppIcons.alerts,
        AppIcons.settings,
        AppIcons.logout,
        AppIcons.search,
        AppIcons.back,
        AppIcons.backSoft,
        AppIcons.chevronRight,
        AppIcons.close,
        AppIcons.menu,
        AppIcons.expand,
        AppIcons.add,
        AppIcons.edit,
        AppIcons.delete,
        AppIcons.save,
        AppIcons.check,
        AppIcons.send,
        AppIcons.camera,
        AppIcons.update,
        AppIcons.checkCircle,
        AppIcons.warning,
        AppIcons.error,
        AppIcons.stop,
        AppIcons.offline,
        AppIcons.sos,
        AppIcons.notifications,
        AppIcons.shareLocation,
        AppIcons.appLogo,
        AppIcons.user,
        AppIcons.userAdd,
        AppIcons.contacts,
        AppIcons.badge,
        AppIcons.birthday,
        AppIcons.phone,
        AppIcons.message,
        AppIcons.email,
        AppIcons.lock,
        AppIcons.microphone,
        AppIcons.listen,
        AppIcons.hearingOff,
        AppIcons.volumeOn,
        AppIcons.volumeOff,
        AppIcons.location,
        AppIcons.myLocation,
        AppIcons.map,
        AppIcons.directions,
        AppIcons.hospital,
        AppIcons.clinic,
        AppIcons.health,
        AppIcons.heart,
        AppIcons.healthTab,
        AppIcons.mapTab,
        AppIcons.eye,
        AppIcons.eyeOff,
        AppIcons.qr,
        AppIcons.flash,
        AppIcons.battery,
        AppIcons.wearable,
        AppIcons.calendar,
        AppIcons.time,
        AppIcons.timer,
      ];
      for (final icon in icons) {
        expect(
          icon.fontFamily,
          'FontAwesomeSolid',
          reason: 'U+${icon.codePoint.toRadixString(16)} không phải Solid',
        );
      }
    });

    test(
      'AppIcons khai báo đủ: số icon trong file khớp danh sách đã kiểm tra',
      () {
        final source = File('lib/theme/app_icons.dart').readAsStringSync();
        final declared = RegExp(
          r'static const FaIconData (\w+) =',
        ).allMatches(source).length;
        expect(
          declared,
          61,
          reason:
              'Thêm icon mới vào AppIcons thì thêm vào danh sách kiểm tra Solid ở trên',
        );
      },
    );
  });

  group('Quy ước mã nguồn', () {
    final dartFiles = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();

    String rel(File f) => f.path.replaceAll('\\', '/');

    List<String> scan(RegExp pattern, {bool Function(String path)? skip}) {
      final offenders = <String>[];
      for (final f in dartFiles) {
        final path = rel(f);
        if (skip != null && skip(path)) continue;
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (lines[i].trimLeft().startsWith('//')) continue;
          if (pattern.hasMatch(lines[i])) offenders.add('$path:${i + 1}');
        }
      }
      return offenders;
    }

    test('không còn Icon(...) / Icons.* của Material trong giao diện', () {
      final offenders = scan(RegExp(r'\bIcons\.\w+|(^|[^A-Za-z_])Icon\('));
      expect(
        offenders,
        isEmpty,
        reason: 'Dùng AppIcon(AppIcons.xxx) thay cho: $offenders',
      );
    });

    test('không khai báo màu riêng ngoài app_colors.dart', () {
      final offenders = scan(
        RegExp(
          r'Color\(0x[0-9A-Fa-f]{8}\)|\bColors\.(red|green|blue|orange|amber|yellow|teal|purple|pink|grey|brown|cyan|indigo|lime)',
        ),
        skip: (path) => path.endsWith('lib/theme/app_colors.dart'),
      );
      expect(offenders, isEmpty, reason: 'Lấy màu từ AppColors: $offenders');
    });

    test('không dùng emoji trong chữ hiển thị trên giao diện', () {
      // Thông báo hệ điều hành và log (thư mục services) không dựng được icon font nên không tính.
      final offenders = scan(
        RegExp('[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}]', unicode: true),
        skip: (path) => path.contains('/services/'),
      );
      expect(
        offenders,
        isEmpty,
        reason: 'Dùng AppIcon thay cho emoji: $offenders',
      );
    });
  });
}
