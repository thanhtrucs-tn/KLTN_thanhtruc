const jwt = require('jsonwebtoken');
const config = require('../config/config');
const AppError = require('../utils/AppError');
const { error } = require('../utils/response');

// Express nhận ra đây là middleware xử lý lỗi vì hàm có đủ 4 tham số.
// Controller gọi next(err) trong catch thì lỗi sẽ chạy tới đây.
// eslint-disable-next-line no-unused-vars
function errorMiddleware(err, req, res, next) {
  // Lỗi có chủ đích: trả đúng mã lỗi và thông báo
  if (err instanceof AppError) {
    return error(res, err.message, err.statusCode, err.errors);
  }

  // Client gửi body không phải JSON hợp lệ (express.json() không đọc được)
  if (err.type === 'entity.parse.failed') {
    return error(res, 'Body JSON không hợp lệ', 400);
  }

  // Giá trị bị trùng ở cột unique, ví dụ đăng ký email đã có → 409
  if (err.name === 'SequelizeUniqueConstraintError') {
    const errors = err.errors.map((e) => ({ field: e.path, message: `${e.path} đã tồn tại` }));
    return error(res, 'Dữ liệu bị trùng', 409, errors);
  }

  // Dữ liệu sai rule trong model (validate: isEmail, min, max, isIn...) → 400
  if (err.name === 'SequelizeValidationError') {
    const errors = err.errors.map((e) => ({ field: e.path, message: e.message }));
    return error(res, 'Dữ liệu không hợp lệ', 400, errors);
  }

  // Khóa ngoại trỏ tới bản ghi không tồn tại, ví dụ relativeId = 999 → 400
  if (err.name === 'SequelizeForeignKeyConstraintError') {
    return error(res, 'Dữ liệu liên kết không tồn tại', 400);
  }

  // Giá trị sai kiểu với cột trong PostgreSQL (ví dụ chữ ở cột số) → 400 thay vì 500
  if (err.name === 'SequelizeDatabaseError' && err.original && err.original.code === '22P02') {
    return error(res, 'Dữ liệu không hợp lệ', 400);
  }

  // Body JSON vượt giới hạn của express.json() → 413
  if (err.type === 'entity.too.large') {
    return error(res, 'Dữ liệu gửi lên quá lớn', 413);
  }

  // Token đăng nhập hết hạn (verifyToken ném ra) → 401, app Flutter tự quay về màn đăng nhập
  if (err instanceof jwt.TokenExpiredError) {
    return error(res, 'Phiên đăng nhập đã hết hạn', 401);
  }

  // Token sai chữ ký, bị sửa, hoặc không đúng định dạng → 401
  if (err instanceof jwt.JsonWebTokenError) {
    return error(res, 'Token không hợp lệ', 401);
  }

  // Lỗi khi upload ảnh (multer)
  if (err.name === 'MulterError') {
    const message = err.code === 'LIMIT_FILE_SIZE' ? 'Ảnh vượt quá 5MB' : 'Tệp tải lên không phải ảnh hợp lệ';
    return error(res, message, 400);
  }

  // Lỗi không lường trước: in ra console để debug, nhưng không gửi chi tiết cho client khi chạy production
  console.error(err);
  const message = config.nodeEnv === 'production' ? 'Đã xảy ra lỗi không mong muốn' : err.message;
  return error(res, message, 500);
}

module.exports = errorMiddleware;
