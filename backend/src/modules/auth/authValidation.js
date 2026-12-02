const Joi = require('joi');

// Body đăng nhập, POST /api/auth/login
const loginSchema = Joi.object({
  email: Joi.string().trim().lowercase().email().required(),
  password: Joi.string().required(),
  // true = người dùng tick "Ghi nhớ đăng nhập" → refresh token sống 30 ngày, không thì 1 ngày
  remember: Joi.boolean().default(false),
});

// Body đăng nhập bằng Google, POST /api/auth/google
const googleSchema = Joi.object({
  // ID token do thư viện đăng nhập Google trên app cấp
  idToken: Joi.string().max(4096).required(),
  remember: Joi.boolean().default(false),
});

// Body đổi/hủy refresh token, POST /api/auth/refresh và /api/auth/logout
const refreshSchema = Joi.object({
  refreshToken: Joi.string().max(200).required(),
});

// Body đăng ký, POST /api/auth/register
// KHÔNG có field role. Nếu nhận role từ client thì ai cũng tự tạo được tài khoản admin.
// Không khai báo role ở đây nên stripUnknown tự bỏ field đó.
const registerSchema = Joi.object({
  email: Joi.string().trim().lowercase().email().max(255).required(),
  // bcrypt chỉ dùng 72 byte đầu của mật khẩu, nên chặn ở 72 để người dùng không bị hiểu nhầm
  password: Joi.string().min(6).max(72).required(),
  name: Joi.string().trim().max(100).allow('', null),
  phone: Joi.string().trim().max(20).allow('', null),
  remember: Joi.boolean().default(false),
});

// Body sửa hồ sơ, PUT /api/auth/profile
// App chỉ gửi những field có thay đổi. Không cho sửa email, password, role ở API này.
const updateProfileSchema = Joi.object({
  name: Joi.string().trim().max(100).allow('', null),
  phone: Joi.string().trim().max(20).allow('', null),
  avatarUrl: Joi.string().trim().max(255).allow('', null),
});

module.exports = { loginSchema, googleSchema, registerSchema, refreshSchema, updateProfileSchema };
