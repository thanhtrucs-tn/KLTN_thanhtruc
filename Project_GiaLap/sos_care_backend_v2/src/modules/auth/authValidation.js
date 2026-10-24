const Joi = require('joi');

// Body đăng nhập, POST /api/auth/login
const loginSchema = Joi.object({
  email: Joi.string().trim().lowercase().email().required(),
  password: Joi.string().required(),
});

// Body đăng ký, POST /api/auth/register
// KHÔNG có field role. Bản cũ cho gửi role: "admin" nên ai cũng tự tạo được tài khoản admin.
// Không khai báo role ở đây nên stripUnknown tự bỏ field đó.
const registerSchema = Joi.object({
  email: Joi.string().trim().lowercase().email().max(255).required(),
  // bcrypt chỉ dùng 72 byte đầu của mật khẩu, nên chặn ở 72 để người dùng không bị hiểu nhầm
  password: Joi.string().min(6).max(72).required(),
  name: Joi.string().trim().max(100).allow('', null),
  phone: Joi.string().trim().max(20).allow('', null),
});

// Body sửa hồ sơ, PUT /api/auth/profile
// App chỉ gửi những field có thay đổi. Không cho sửa email, password, role ở API này.
const updateProfileSchema = Joi.object({
  name: Joi.string().trim().max(100).allow('', null),
  phone: Joi.string().trim().max(20).allow('', null),
  avatarUrl: Joi.string().trim().max(255).allow('', null),
});

module.exports = { loginSchema, registerSchema, updateProfileSchema };
