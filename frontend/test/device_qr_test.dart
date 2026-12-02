import 'package:flutter_test/flutter_test.dart';
import 'package:kltn_thanhtruc/features/device/utils/device_qr.dart';

void main() {
  test('mã thiết bị hợp lệ được cắt khoảng trắng hai đầu', () {
    expect(parseDeviceCode('  ELDERLY-001\n'), 'ELDERLY-001');
  });

  test('rỗng, quá dài, nhiều dòng hoặc đường link thì không hợp lệ', () {
    expect(parseDeviceCode(null), isNull);
    expect(parseDeviceCode('   '), isNull);
    expect(parseDeviceCode('A' * 31), isNull);
    expect(parseDeviceCode('A\nB'), isNull);
    expect(parseDeviceCode('https://example.com'), isNull);
  });

  test('đúng 30 ký tự vẫn hợp lệ', () {
    expect(parseDeviceCode('A' * 30), 'A' * 30);
  });
}
