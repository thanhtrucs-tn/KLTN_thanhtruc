const { verifyToken } = require('../../utils/token');
const { error } = require('../../utils/response');

// Kiểm tra người dùng đã đăng nhập chưa.
// App Flutter gửi kèm mỗi request header:  Authorization: Bearer <token>
//
// Xong bước này, req.user = { id, email, role } để controller biết ai đang gọi API
// (relativeController, alertController dùng req.user.id).
function authMiddleware(req, res, next) {
  const header = req.headers.authorization || '';
  if (!header.startsWith('Bearer ')) {
    return error(res, 'Bạn chưa đăng nhập', 401);
  }

  const token = header.slice('Bearer '.length).trim();

  let payload;
  try {
    payload = verifyToken(token);
  } catch (err) {
    // errorMiddleware trả 401 "Token không hợp lệ" / "Phiên đăng nhập đã hết hạn"
    return next(err);
  }

  req.user = { id: payload.id, email: payload.email, role: payload.role };
  next();
}

module.exports = authMiddleware;
