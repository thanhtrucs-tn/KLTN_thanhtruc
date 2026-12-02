// Route /api/auth.
const express = require('express');
const authMiddleware = require('./authMiddleware');
const validate = require('../../middleware/validateMiddleware');
const { uploadAvatar } = require('../../middleware/uploadMiddleware');
const authController = require('./authController');
const {
  registerSchema,
  loginSchema,
  googleSchema,
  refreshSchema,
  updateProfileSchema,
} = require('./authValidation');

const router = express.Router();

// Chưa đăng nhập vẫn gọi được
router.post('/register', validate(registerSchema), authController.register);
router.post('/login', validate(loginSchema), authController.login);
// Đăng nhập bằng Google (chỉ cho email đã đăng ký)
router.post('/google', validate(googleSchema), authController.googleLogin);
// Đổi refresh token lấy access token mới. Không cần authMiddleware vì lúc này access token đã hết hạn.
router.post('/refresh', validate(refreshSchema), authController.refresh);
// Không cần authMiddleware: access token có thể đã hết hạn, mà người giữ refresh token mới là người có quyền hủy nó.
router.post('/logout', validate(refreshSchema), authController.logout);

// Phải đăng nhập. Gắn authMiddleware từng route vì register/login ở trên không cần.
router.get('/profile', authMiddleware, authController.getProfile);
router.put('/profile', authMiddleware, validate(updateProfileSchema), authController.updateProfile);
router.put('/avatar', authMiddleware, uploadAvatar, authController.uploadAvatar);

module.exports = router;
