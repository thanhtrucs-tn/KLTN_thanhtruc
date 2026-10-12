const jwt = require('jsonwebtoken');
const config = require('../config/config');

// Tạo token sau khi đăng ký / đăng nhập thành công.
// Payload chỉ có id, email, role: đủ để biết ai đang gọi API. Không bao giờ để mật khẩu vào đây,
// vì ai cầm token cũng giải mã đọc được payload (token được ký, không được mã hóa).
function signToken(user) {
  const payload = { id: user.id, email: user.email, role: user.role };
  return jwt.sign(payload, config.jwt.secret, { expiresIn: config.jwt.expiresIn });
}

// Kiểm tra token client gửi lên.
// Đúng: trả về payload { id, email, role, iat, exp }
// Sai chữ ký / bị sửa / hết hạn: ném lỗi, errorMiddleware đổi thành 401.
// Dùng ở authMiddleware (HTTP) và sockets/socketHandler.js (Socket.IO).
function verifyToken(token) {
  return jwt.verify(token, config.jwt.secret, { algorithms: ['HS256'] });
}

module.exports = { signToken, verifyToken };
