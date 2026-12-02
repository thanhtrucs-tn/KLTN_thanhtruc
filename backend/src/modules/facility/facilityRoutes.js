// Route /api/facilities: tìm bệnh viện, phòng khám gần một tọa độ.
const express = require('express');
const authMiddleware = require('../auth/authMiddleware');
const validate = require('../../middleware/validateMiddleware');
const facilityController = require('./facilityController');
const { nearbyQuerySchema } = require('./facilityValidation');

const router = express.Router();

// Tìm cơ sở y tế gần vị trí SOS: chỉ tài khoản đã đăng nhập mới gọi được.
router.use(authMiddleware);

router.get(
  '/nearby',
  validate(nearbyQuerySchema, 'query'),
  facilityController.nearby,
);

module.exports = router;
