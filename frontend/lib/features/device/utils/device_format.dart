String _two(int n) => n.toString().padLeft(2, '0');

/// "09:24 30/11/2026".
String deviceStamp(DateTime d) =>
    '${_two(d.hour)}:${_two(d.minute)} ${_two(d.day)}/${_two(d.month)}/${d.year}';

/// Phiên bản firmware hiển thị. Backend chưa nhận phiên bản từ thiết bị nên đây là số mô phỏng.
const String kFirmwareVersion = '1.4.2';
