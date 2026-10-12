const express = require('express');
const authMiddleware = require('../middleware/authMiddleware');
const validate = require('../middleware/validateMiddleware');
const authController = require('../controllers/authController');
const { registerSchema, loginSchema, updateProfileSchema } = require('../validations/authValidation');

const router = express.Router();

// Chưa đăng nhập vẫn gọi được
router.post('/register', validate(registerSchema), authController.register);
router.post('/login', validate(loginSchema), authController.login);

// Phải đăng nhập. Gắn authMiddleware từng route vì register/login ở trên không cần.
router.get('/profile', authMiddleware, authController.getProfile);
router.put('/profile', authMiddleware, validate(updateProfileSchema), authController.updateProfile);

module.exports = router;
