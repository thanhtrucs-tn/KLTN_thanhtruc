const express = require('express');
const { success } = require('../utils/response');

const router = express.Router();

// Kiểm tra server còn sống không (không cần đăng nhập)
router.get('/health', (req, res) => {
  return success(res, { status: 'ok', uptime: process.uptime() }, 'Server đang hoạt động');
});

router.use('/api/auth', require('./authRoutes'));
router.use('/api/relatives', require('./relativeRoutes'));
router.use('/api/alerts', require('./alertRoutes'));
router.use('/api', require('./deviceRoutes')); // /api/sos, /api/events, /api/location, /api/device/...

module.exports = router;
