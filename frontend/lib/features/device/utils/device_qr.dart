/// Độ dài tối đa của mã thiết bị (khớp giới hạn ô "Mã/Tên thiết bị đeo").
const int kDeviceCodeMaxLength = 30;

/// Đọc nội dung mã QR trên thiết bị. Mã QR chỉ chứa đúng MÃ THIẾT BỊ (ví dụ `ELDERLY-001`).
/// Trả null nếu không hợp lệ: rỗng, quá dài, nhiều dòng, hoặc là đường link.
String? parseDeviceCode(String? raw) {
  final code = raw?.trim() ?? '';
  if (code.isEmpty || code.length > kDeviceCodeMaxLength) return null;
  if (code.contains('\n') || code.contains('\r') || code.contains('://')) {
    return null;
  }
  return code;
}
