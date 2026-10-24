const express = require('express');
const authMiddleware = require('./authMiddleware');
const validate = require('../../middleware/validateMiddleware');
const { uploadAvatar } = require('../../middleware/uploadMiddleware');
const authController = require('./authController');
const { registerSchema, loginSchema, updateProfileSchema } = require('./authValidation');

const router = express.Router();

// Chưa đăng nhập vẫn gọi được
router.post('/register', validate(registerSchema), authController.register);
router.post('/login', validate(loginSchema), authController.login);

// Phải đăng nhập. Gắn authMiddleware từng route vì register/login ở trên không cần.
router.get('/profile', authMiddleware, authController.getProfile);
router.put('/profile', authMiddleware, validate(updateProfileSchema), authController.updateProfile);
router.put('/avatar', authMiddleware, uploadAvatar, authController.uploadAvatar);

module.exports = router;
