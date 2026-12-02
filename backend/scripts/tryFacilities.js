// Gọi Overpass THẬT để xem kết quả tìm cơ sở y tế (cần mạng).
//   node scripts/tryFacilities.js <lat> <lng> [bán kính mét] [cap-cuu]
// Ví dụ:
//   node scripts/tryFacilities.js 10.7995 106.6745
//   node scripts/tryFacilities.js 10.7995 106.6745 3000 cap-cuu
const facilityService = require('../src/modules/facility/facilityService');

async function main() {
  const [latArg, lngArg, radiusArg, flag] = process.argv.slice(2);
  const lat = Number(latArg);
  const lng = Number(lngArg);
  if (!Number.isFinite(lat) || !Number.isFinite(lng)) {
    console.log('Cách dùng: node scripts/tryFacilities.js <lat> <lng> [bán kính mét] [cap-cuu]');
    process.exit(1);
  }
  const radius = radiusArg ? Number(radiusArg) : 3000;
  const emergencyOnly = flag === 'cap-cuu';

  const started = Date.now();
  const items = await facilityService.findNearby({ lat, lng, radius, emergencyOnly });
  console.log(`Tìm thấy ${items.length} cơ sở trong ${radius} m (${Date.now() - started} ms)\n`);
  console.table(items.map((i) => ({
    ten: i.name,
    loai: i.type === 'hospital' ? 'Bệnh viện' : 'Phòng khám/Trạm',
    capCuu: i.hasEmergency ? 'có' : '',
    khoangCach: i.distanceMeters < 1000 ? `${i.distanceMeters} m` : `${(i.distanceMeters / 1000).toFixed(1)} km`,
    phut: i.etaMinutes,
    dienThoai: i.phone || '',
  })));

  // Gọi lần 2 để thấy cache
  const t2 = Date.now();
  await facilityService.findNearby({ lat, lng, radius, emergencyOnly });
  console.log(`\nGọi lại lần 2 (cache): ${Date.now() - t2} ms`);
}

main().catch((err) => {
  console.error(`Lỗi: ${err.message} (status ${err.statusCode || '?'})`);
  process.exit(1);
});
