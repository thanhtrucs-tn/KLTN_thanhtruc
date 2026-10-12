// Mọi response của API đều có cùng một dạng:
// { success, data, message, errors }
// App Flutter đọc đúng dạng này (ApiClient chỉ lấy phần "data"), nên không được đổi.

function success(res, data = null, message = 'Thành công', statusCode = 200, meta = null) {
  const body = { success: true, data, message, errors: null };
  if (meta) {
    body.meta = meta;
  }
  return res.status(statusCode).json(body);
}

function error(res, message = 'Đã xảy ra lỗi', statusCode = 500, errors = null) {
  return res.status(statusCode).json({ success: false, data: null, message, errors });
}

module.exports = { success, error };
