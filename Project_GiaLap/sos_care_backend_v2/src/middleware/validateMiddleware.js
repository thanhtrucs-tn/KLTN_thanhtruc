const { error } = require('../utils/response');

// Tạo một middleware kiểm tra dữ liệu bằng Joi schema.
// Cách dùng trong route:
//   router.post('/', validate(createRelativeSchema), relativeController.create);
//   router.get('/', validate(listAlertSchema, 'query'), alertController.list);
//
// source = 'body'  → kiểm tra req.body (mặc định)
// source = 'query' → kiểm tra req.query (?limit=10&offset=0)
function validate(schema, source = 'body') {
  return (req, res, next) => {
    const { error: joiError, value } = schema.validate(req[source], {
      abortEarly: false,  // báo hết các field sai một lần, không dừng ở field đầu tiên
      stripUnknown: true, // bỏ các field không khai báo trong schema
    });

    if (joiError) {
      const errors = joiError.details.map((detail) => ({
        field: detail.path.join('.'),
        message: detail.message,
      }));
      return error(res, 'Dữ liệu không hợp lệ', 400, errors);
    }

    // Thay dữ liệu gốc bằng dữ liệu đã được Joi làm sạch (đổi kiểu, thêm giá trị mặc định)
    req[source] = value;
    next();
  };
}

module.exports = validate;
