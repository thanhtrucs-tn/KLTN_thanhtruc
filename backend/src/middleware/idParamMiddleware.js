const { error } = require('../utils/response');

// Dùng cho router.param('id', idParam): chặn id không phải số nguyên dương
// (ví dụ /api/relatives/abc) ngay từ đầu, trước khi truy vấn PostgreSQL.
// Nếu không chặn, PostgreSQL báo lỗi "invalid input syntax for type integer" và app nhận 500.
// Cũng nhờ đó req.params.id luôn an toàn khi ghép vào tên file (upload avatar).
function idParam(req, res, next, value) {
  if (!/^[1-9]\d{0,9}$/.test(value) || Number(value) > 2147483647) {
    return error(res, 'ID không hợp lệ', 400);
  }
  next();
}

module.exports = idParam;
