const express = require('express');
const authMiddleware = require('../middleware/authMiddleware');
const validate = require('../middleware/validateMiddleware');
const idParam = require('../middleware/idParamMiddleware');
const alertController = require('../controllers/alertController');
const { listAlertSchema, createAlertSchema } = require('../validations/alertValidation');

const router = express.Router();

router.use(authMiddleware);

// :id phải là số nguyên dương
router.param('id', idParam);

router.get('/', validate(listAlertSchema, 'query'), alertController.list);
router.post('/', validate(createAlertSchema), alertController.createManual);
// Đặt route cố định "mark-all-read" trước các route có :id
router.post('/mark-all-read', alertController.markAllRead);
router.patch('/:id/acknowledge', alertController.acknowledge);
router.patch('/:id/read', alertController.markRead);

module.exports = router;
