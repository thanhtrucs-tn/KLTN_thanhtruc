const crypto = require('crypto');
const config = require('../../config/config');
const { error } = require('../../utils/response');

// So sánh hai chuỗi trong thời gian không phụ thuộc vào vị trí ký tự sai đầu tiên,
// để không dò được token thiết bị bằng cách đo thời gian phản hồi.
function safeEqual(a, b) {
  const hashA = crypto.createHash('sha256').update(a).digest();
  const hashB = crypto.createHash('sha256').update(b).digest();
  return crypto.timingSafeEqual(hashA, hashB);
}

// Kiểm tra request đến từ thiết bị thật, không phải ai đó tự gửi SOS giả.
// Thiết bị gửi kèm header:  X-Device-Token: <giá trị DEVICE_TOKEN trong .env.production>
//
// Nếu DEVICE_TOKEN để trống trong .env.production thì bỏ qua bước kiểm tra
// (chỉ bật khi firmware đã gửi header này).
function deviceAuthMiddleware(req, res, next) {
  if (!config.deviceToken) {
    return next();
  }

  const token = req.headers['x-device-token'];
  if (typeof token !== 'string' || !safeEqual(token, config.deviceToken)) {
    return error(res, 'Thiết bị không hợp lệ', 401);
  }

  next();
}

module.exports = deviceAuthMiddleware;
