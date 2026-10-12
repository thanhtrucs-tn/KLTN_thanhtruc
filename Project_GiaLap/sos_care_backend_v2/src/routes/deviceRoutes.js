const express = require('express');
const deviceAuthMiddleware = require('../middleware/deviceAuthMiddleware');
const validate = require('../middleware/validateMiddleware');
const deviceController = require('../controllers/deviceController');
const {
  sosSchema, eventSchema, locationSchema, statusSchema, batterySchema,
} = require('../validations/deviceValidation');

// Router này được gắn ở /api, nên đường dẫn đầy đủ là /api/sos, /api/events, ...
// (giữ đúng đường dẫn simulator đang gọi)
const router = express.Router();

// Gắn deviceAuthMiddleware vào từng route (không dùng router.use) vì router này nằm ở /api:
// router.use sẽ chạy cả với những đường dẫn /api/... không phải của thiết bị.
router.post('/sos', deviceAuthMiddleware, validate(sosSchema), deviceController.receiveSos);
router.post('/events', deviceAuthMiddleware, validate(eventSchema), deviceController.receiveEvent);
router.post('/location', deviceAuthMiddleware, validate(locationSchema), deviceController.receiveLocation);
router.post('/device/status', deviceAuthMiddleware, validate(statusSchema), deviceController.receiveStatus);
router.post('/device/battery', deviceAuthMiddleware, validate(batterySchema), deviceController.receiveBattery);

module.exports = router;
