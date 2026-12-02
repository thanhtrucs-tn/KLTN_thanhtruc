// Lỗi "có chủ đích": controller ném ra khi biết rõ chuyện gì sai,
// ví dụ: throw new AppError('Không tìm thấy người thân', 404);
// errorMiddleware sẽ bắt và trả về đúng statusCode + message này cho client.
class AppError extends Error {
  constructor(message, statusCode = 400, errors = null) {
    super(message);
    this.statusCode = statusCode;
    this.errors = errors;
  }
}

module.exports = AppError;
