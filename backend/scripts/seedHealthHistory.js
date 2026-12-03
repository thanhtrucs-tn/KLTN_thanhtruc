// Tạo lịch sử đo giả cho MỘT thiết bị để xem thử màn "Theo dõi sức khỏe" (CHỈ dùng trên DB dev/test).
//   node scripts/seedHealthHistory.js <mã thiết bị> [số ngày, mặc định 60]
//   (chạy trong Docker: docker compose --env-file .env.production exec backend node scripts/seedHealthHistory.js ELDERLY-001)
//
// Mỗi 30 phút một lần đo: nhịp tim, SpO2, nhiệt độ dao động quanh mức bình thường,
// thỉnh thoảng có một lần vượt ngưỡng và một lần thiết bị mất kết nối.
// Xóa số đo cũ của thiết bị trong khoảng ngày đó trước khi tạo, nên chạy lại nhiều lần không bị trùng.
require('../src/config/config');
const { Op } = require('sequelize');
const { sequelize, Device, DeviceStatus } = require('../src/models');

const STEP_MS = 30 * 60 * 1000;

// Số giả lập ổn định theo vị trí (chạy lại ra cùng dữ liệu)
function noise(seed) {
  const x = Math.sin(seed * 12.9898) * 43758.5453;
  return x - Math.floor(x);
}

async function main() {
  const [deviceCode, daysArg] = process.argv.slice(2);
  if (!deviceCode) {
    console.error('Cách dùng: node scripts/seedHealthHistory.js <mã thiết bị> [số ngày]');
    process.exit(1);
  }
  const days = Number(daysArg) || 60;

  const device = await Device.findOne({ where: { deviceCode } });
  if (!device) {
    console.error(`Không có thiết bị mã ${deviceCode}`);
    process.exit(1);
  }

  const end = Date.now();
  const start = end - days * 24 * 60 * 60 * 1000;
  const rows = [];
  for (let t = start, i = 0; t < end; t += STEP_MS, i += 1) {
    const hour = new Date(t).getUTCHours() + 7; // giờ Việt Nam
    const asleep = hour % 24 < 6;
    const spike = i % 241 === 120; // khoảng 5 ngày một lần vượt ngưỡng
    const offline = i % 1440 >= 700 && i % 1440 < 702; // khoảng 30 ngày một lần mất kết nối 1 giờ
    rows.push({
      deviceId: device.id,
      batteryPercent: 100 - (i % 96),
      heartRateBpm: offline ? null : spike ? 128 : Math.round((asleep ? 62 : 74) + noise(i) * 14),
      spo2Percent: offline ? null : spike ? 91 : Math.round(95 + noise(i + 1) * 4),
      temperatureC: offline ? null : Math.round((36.3 + noise(i + 2) * 0.7 + (spike ? 1.2 : 0)) * 10) / 10,
      isOnline: !offline,
      timestamp: new Date(t),
    });
  }

  await sequelize.transaction(async (transaction) => {
    await DeviceStatus.destroy({
      where: { deviceId: device.id, timestamp: { [Op.gte]: new Date(start), [Op.lt]: new Date(end) } },
      transaction,
    });
    await DeviceStatus.bulkCreate(rows, { transaction });
  });

  console.log(`Đã tạo ${rows.length} lần đo trong ${days} ngày cho thiết bị ${deviceCode}`);
  await sequelize.close();
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
