const express = require('express');
const authMiddleware = require('../middleware/authMiddleware');
const validate = require('../middleware/validateMiddleware');
const idParam = require('../middleware/idParamMiddleware');
const { uploadAvatar } = require('../middleware/uploadMiddleware');
const relativeController = require('../controllers/relativeController');
const { createRelativeSchema, updateRelativeSchema } = require('../validations/relativeValidation');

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

module.exports = router;
