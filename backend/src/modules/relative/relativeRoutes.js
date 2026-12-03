// Route /api/relatives: người thân, danh bạ khẩn cấp, ảnh đại diện.
const express = require('express');
const authMiddleware = require('../auth/authMiddleware');
const validate = require('../../middleware/validateMiddleware');
const idParam = require('../../middleware/idParamMiddleware');
const { uploadAvatar } = require('../../middleware/uploadMiddleware');
const relativeController = require('./relativeController');
const { createRelativeSchema, updateRelativeSchema, sirenSchema } = require('./relativeValidation');
const healthController = require('../health/healthController');
const { healthQuerySchema } = require('../health/healthValidation');

const router = express.Router();

// Mọi route bên dưới đều phải đăng nhập
router.use(authMiddleware);

// :id phải là số nguyên dương (chạy trước cả upload avatar)
router.param('id', idParam);

router.get('/', relativeController.list);
router.get('/:id', relativeController.getById);
router.post('/', validate(createRelativeSchema), relativeController.create);
router.put('/:id', validate(updateRelativeSchema), relativeController.update);
router.delete('/:id', relativeController.remove);
router.put('/:id/avatar', uploadAvatar, relativeController.uploadAvatar);
// Báo động từ xa: bật/tắt còi trên thiết bị của người thân
router.post('/:id/siren', validate(sirenSchema), relativeController.siren);
// Màn "Theo dõi sức khỏe": số liệu theo kỳ + so sánh kỳ trước
router.get('/:id/health', validate(healthQuerySchema, 'query'), healthController.getHealth);

module.exports = router;
