const AppError = require('../../utils/AppError');

// Tìm bệnh viện / trạm y tế quanh một tọa độ.
// Dữ liệu lấy từ OpenStreetMap qua Overpass API (miễn phí, không cần key).
// Dùng chung cho: API /api/facilities/nearby, khối "Nơi cấp cứu gần nhất" và tool của chatbot.

// Có thể đổi endpoint bằng biến môi trường OVERPASS_URL khi mạng chặn server mặc định.
const OVERPASS_URL = process.env.OVERPASS_URL || 'https://overpass-api.de/api/interpreter';
const REQUEST_TIMEOUT_MS = 15000;
// Bệnh viện ít thay đổi nên giữ kết quả 1 ngày, đỡ gọi Overpass (bên đó giới hạn số request).
const CACHE_TTL_MS = 24 * 60 * 60 * 1000;
const MAX_RESULTS = 20;
// Tốc độ ước tính khi đi xe máy trong phố, dùng để đổi khoảng cách ra số phút.
const CITY_SPEED_KMH = 25;

// key "lat,lng,radius" (tọa độ làm tròn) -> { at: thời điểm lưu, items: danh sách đã chuẩn hoá }
const cache = new Map();

// Khoảng cách đường chim bay giữa 2 tọa độ, đơn vị mét (công thức Haversine).
// Trái Đất coi như hình cầu bán kính 6371 km; sai số dưới 0,5%, đủ dùng để xếp thứ tự.
function distanceMeters(lat1, lng1, lat2, lng2) {
  const R = 6371000;
  const toRad = (deg) => (deg * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);
  const a = Math.sin(dLat / 2) ** 2
    + Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLng / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(a));
}

// Số phút đi xe ước tính (luôn ít nhất 1 phút). App phải hiển thị là "khoảng".
function etaMinutes(meters) {
  return Math.max(1, Math.round((meters / 1000 / CITY_SPEED_KMH) * 60));
}

// Câu truy vấn Overpass (thử được trên https://overpass-turbo.eu).
// - nwr = node/way/relation: bệnh viện thường được vẽ là một vùng (way), không phải một điểm.
// - amenity=hospital|clinic: bệnh viện, phòng khám; healthcare=centre: trạm y tế phường.
// - "out center tags": với vùng thì trả về điểm giữa, kèm toàn bộ tag (tên, số điện thoại...).
function buildQuery(lat, lng, radius) {
  return `[out:json][timeout:15];
(
  nwr["amenity"~"^(hospital|clinic)$"](around:${radius},${lat},${lng});
  nwr["healthcare"~"^(hospital|centre|clinic)$"](around:${radius},${lat},${lng});
);
out center tags ${MAX_RESULTS * 3};`;
}

// Ghép địa chỉ từ các tag addr:* (nhiều nơi trên OSM không có, khi đó trả null).
function buildAddress(tags) {
  if (tags['addr:full']) return tags['addr:full'];
  const street = [tags['addr:housenumber'], tags['addr:street']].filter(Boolean).join(' ');
  const parts = [street, tags['addr:subdistrict'], tags['addr:district']].filter(Boolean);
  return parts.length ? parts.join(', ') : null;
}

// Một phần tử OSM → object gọn cho app (camelCase). Trả null nếu không dùng được.
function toFacility(el, originLat, originLng) {
  const tags = el.tags || {};
  // Không có tên thì người dùng không biết đó là đâu → bỏ.
  const name = tags['name:vi'] || tags.name;
  if (!name) return null;

  // node có lat/lon trực tiếp; way/relation có điểm giữa trong "center".
  const latitude = el.lat ?? el.center?.lat;
  const longitude = el.lon ?? el.center?.lon;
  if (latitude == null || longitude == null) return null;

  const isHospital = tags.amenity === 'hospital' || tags.healthcare === 'hospital';
  const meters = Math.round(distanceMeters(originLat, originLng, latitude, longitude));

  return {
    id: `${el.type}/${el.id}`,
    name,
    type: isHospital ? 'hospital' : 'clinic',
    // OSM ở Việt Nam ít khi gắn emergency=yes; coi bệnh viện là có cấp cứu,
    // trừ khi được ghi rõ emergency=no.
    hasEmergency: tags.emergency === 'yes' || (isHospital && tags.emergency !== 'no'),
    latitude,
    longitude,
    address: buildAddress(tags),
    phone: tags.phone || tags['contact:phone'] || null,
    openingHours: tags.opening_hours || null,
    distanceMeters: meters,
    etaMinutes: etaMinutes(meters),
  };
}

// Danh sách phần tử OSM → danh sách cơ sở đã lọc, bỏ trùng, xếp gần → xa.
function normalize(elements, originLat, originLng) {
  const items = elements
    .map((el) => toFacility(el, originLat, originLng))
    .filter(Boolean)
    .sort((a, b) => a.distanceMeters - b.distanceMeters);

  // Một bệnh viện có thể xuất hiện 2 lần (vừa là điểm vừa là vùng, hoặc khớp cả 2 điều kiện).
  // Giữ cái gần hơn (đứng trước sau khi sort).
  const seen = new Set();
  return items.filter((item) => {
    const key = item.name.trim().toLowerCase();
    if (seen.has(key)) return false;
    seen.add(key);
    return true;
  });
}

// Làm tròn 3 chữ số thập phân (~100 m): đứng xê dịch vài bước vẫn dùng lại được cache.
function cacheKey(lat, lng, radius) {
  return `${lat.toFixed(3)},${lng.toFixed(3)},${radius}`;
}

// Gọi Overpass, trả về mảng elements thô.
async function fetchFromOverpass(lat, lng, radius) {
  let response;
  try {
    response = await fetch(OVERPASS_URL, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({ data: buildQuery(lat, lng, radius) }),
      signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS),
    });
  } catch (err) {
    // Mất mạng, DNS lỗi hoặc quá 15 giây
    throw new AppError('Không lấy được danh sách cơ sở y tế, vui lòng thử lại', 503);
  }

  // 429: gọi quá nhiều; 504: Overpass quá tải
  if (!response.ok) {
    throw new AppError('Không lấy được danh sách cơ sở y tế, vui lòng thử lại', 503);
  }

  const data = await response.json();
  return Array.isArray(data.elements) ? data.elements : [];
}

// Hàm chính.
// lat, lng: vị trí cần tìm quanh đó. radius: mét. emergencyOnly: chỉ lấy nơi có cấp cứu.
// Trả về tối đa 20 cơ sở, gần nhất đứng đầu.
async function findNearby({ lat, lng, radius = 3000, emergencyOnly = false }) {
  const key = cacheKey(lat, lng, radius);
  const cached = cache.get(key);

  let items;
  if (cached && Date.now() - cached.at < CACHE_TTL_MS) {
    items = cached.items;
  } else {
    const elements = await fetchFromOverpass(lat, lng, radius);
    items = normalize(elements, lat, lng);
    cache.set(key, { at: Date.now(), items });
  }

  // Lọc sau khi lấy cache: 1 lần gọi Overpass dùng được cho cả "tất cả" lẫn "chỉ cấp cứu".
  const result = emergencyOnly ? items.filter((item) => item.hasEmergency) : items;
  return result.slice(0, MAX_RESULTS);
}

// Chỉ dùng trong test: xoá cache giữa các lần chạy.
function clearCache() {
  cache.clear();
}

module.exports = {
  findNearby,
  distanceMeters,
  etaMinutes,
  buildQuery,
  toFacility,
  normalize,
  clearCache,
};
