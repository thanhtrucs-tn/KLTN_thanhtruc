const express = require('express');
const { success } = require('./utils/response');

const router = express.Router();

// Kiểm tra server còn sống không (không cần đăng nhập)
router.get('/health', (req, res) => {
  return success(res, { status: 'ok', uptime: process.uptime() }, 'Server đang hoạt động');
});

router.use('/api/auth', require('./modules/auth/authRoutes'));
router.use('/api/relatives', require('./modules/relative/relativeRoutes'));
router.use('/api/alerts', require('./modules/alert/alertRoutes'));
router.use('/api/facilities', require('./modules/facility/facilityRoutes')); // /api/facilities/nearby
router.use('/api/chat', require('./modules/chat/chatRoutes'));
router.use('/api', require('./modules/device/deviceRoutes')); // /api/sos, /api/events, /api/location, /api/device/...

module.exports = router;
