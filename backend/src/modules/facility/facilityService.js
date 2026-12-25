const AppError = require('../../utils/AppError');

// Tìm bệnh viện / trạm y tế quanh một tọa độ.
// Dữ liệu lấy từ OpenStreetMap qua Overpass API (miễn phí, không cần key).
// Dùng chung cho: API /api/facilities/nearby, khối "Nơi cấp cứu gần nhất" và tool của chatbot.

// Có thể đổi endpoint bằng biến môi trường OVERPASS_URL (nhiều địa chỉ cách nhau bằng dấu phẩy).
// Gọi lần lượt từng địa chỉ, cái nào lỗi thì thử cái kế tiếp: overpass-api.de hay trả 406/429/504
// với server đặt trên đám mây, nên có thêm hai máy chủ dự phòng công cộng.
const OVERPASS_URLS = (process.env.OVERPASS_URL
  || 'https://overpass-api.de/api/interpreter,https://overpass.kumi.systems/api/interpreter,https://overpass.private.coffee/api/interpreter')
  .split(',')
  .map((u) => u.trim())
  .filter(Boolean);
// Overpass từ chối (406) yêu cầu không tự giới thiệu, nên khai báo tên ứng dụng.
const USER_AGENT = 'SOSCare/1.0 (nearby-facilities)';
// App chờ tối đa 15 giây cho mỗi yêu cầu, nên phải trả lời sớm hơn: mỗi lần gọi chờ tối đa 4 giây,
// toàn bộ giai đoạn Overpass tối đa 8 giây, phần còn lại dành cho nguồn dự phòng Nominatim.
const REQUEST_TIMEOUT_MS = 4000;
const OVERPASS_BUDGET_MS = 8000;
const NOMINATIM_URL = process.env.NOMINATIM_URL || 'https://nominatim.openstreetmap.org/search';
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
//   Không ghi giới hạn số lượng: Overpass cắt theo id chứ không theo khoảng cách, giới hạn sẽ
//   làm mất nơi gần nhất ở khu đông cơ sở y tế. Xếp gần → xa xong mới cắt (findNearby).
function buildQuery(lat, lng, radius) {
  return `[out:json][timeout:5];
(
  nwr["amenity"~"^(hospital|clinic)$"](around:${radius},${lat},${lng});
  nwr["healthcare"~"^(hospital|centre|clinic)$"](around:${radius},${lat},${lng});
);
out center tags;`;
}

// Ghép địa chỉ từ các tag addr:* (nhiều nơi trên OSM không có, khi đó trả null).
function buildAddress(tags) {
  if (tags['addr:full']) return tags['addr:full'];
  const street = [tags['addr:housenumber'], tags['addr:street']].filter(Boolean).join(' ');
  const parts = [street, tags['addr:subdistrict'], tags['addr:district']].filter(Boolean);
  return parts.length ? parts.join(', ') : null;
}

// Nơi không giúp được khi cấp cứu nhưng trên OSM hay bị gắn nhãn phòng khám/bệnh viện.
const NON_MEDICAL_NAME = /eye ?wear|optical|mắt kính|kính mắt|kính thuốc|nha khoa|dental|th[ẩấ]m mỹ|(?<!\p{L})spa(?!\p{L})|skin ?clinic|kinh lạc/iu;
const NON_EMERGENCY_SPECIALITIES = new Set([
  'dentist', 'dentistry', 'orthodontics', 'plastic_surgery', 'dermatology', 'optometry',
]);

// true nếu là tiệm kính, nha khoa, thẩm mỹ, spa... Ghi rõ có cấp cứu, hoặc là cơ sở đa khoa, thì luôn giữ.
function isNonEmergencyPlace(tags, name) {
  if (tags.emergency === 'yes') return false;
  if (['optometrist', 'dentist'].includes(tags.healthcare) || tags.amenity === 'dentist') return true;
  const normalized = name.normalize('NFC');
  if (/đa khoa/iu.test(normalized)) return false;
  if (NON_MEDICAL_NAME.test(normalized)) return true;
  const specialities = (tags['healthcare:speciality'] || '')
    .split(';').map((s) => s.trim()).filter(Boolean);
  return specialities.length > 0 && specialities.every((s) => NON_EMERGENCY_SPECIALITIES.has(s));
}

// Một phần tử OSM → object gọn cho app (camelCase). Trả null nếu không dùng được.
function toFacility(el, originLat, originLng) {
  const tags = el.tags || {};
  // Không có tên thì người dùng không biết đó là đâu → bỏ.
  const name = tags['name:vi'] || tags.name;
  if (!name) return null;
  if (isNonEmergencyPlace(tags, name)) return null;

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

// Gọi một máy chủ Overpass, trả về mảng elements thô. Lỗi thì ném Error có mô tả lý do.
async function fetchOnce(url, lat, lng, radius) {
  const response = await fetch(url, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/x-www-form-urlencoded',
      Accept: 'application/json',
      'User-Agent': USER_AGENT,
    },
    body: new URLSearchParams({ data: buildQuery(lat, lng, radius) }),
    signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS),
  });
  // 406: bị từ chối; 429: gọi quá nhiều; 504: Overpass quá tải
  if (!response.ok) throw new Error(`HTTP ${response.status}`);
  const data = await response.json();
  return Array.isArray(data.elements) ? data.elements : [];
}

// Thử lần lượt các máy chủ Overpass, dùng kết quả của máy chủ đầu tiên trả lời được.
// Quá ngân sách thời gian thì bỏ cuộc để còn kịp chuyển sang nguồn dự phòng.
async function fetchFromOverpass(lat, lng, radius) {
  const startedAt = Date.now();
  for (const url of OVERPASS_URLS) {
    if (Date.now() - startedAt >= OVERPASS_BUDGET_MS) break;
    try {
      return await fetchOnce(url, lat, lng, radius);
    } catch (err) {
      // Ghi log để biết vì sao lỗi (app chỉ thấy một câu thông báo chung)
      console.warn(`Overpass ${new URL(url).host} lỗi: ${err.message}`);
    }
  }
  return null;
}

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

// Nguồn dự phòng: Nominatim (cùng dữ liệu OpenStreetMap, chạy hệ thống khác Overpass).
// Quy định của họ: tối đa 1 yêu cầu mỗi giây, có User-Agent. Kết quả được cache 24 giờ nên ít khi gọi.
// Trả về mảng cùng dạng với Overpass ({type, id, lat, lon, tags}) để dùng chung normalize().
async function fetchFromNominatim(lat, lng, radius) {
  const dLat = radius / 111320;
  const dLng = radius / (111320 * Math.cos((lat * Math.PI) / 180));
  // viewbox = trái, trên, phải, dưới
  const viewbox = [lng - dLng, lat + dLat, lng + dLng, lat - dLat].join(',');
  const elements = [];
  let anySuccess = false;

  for (const term of ['hospital', 'clinic']) {
    if (anySuccess) await sleep(1100);
    const params = new URLSearchParams({
      q: term,
      format: 'jsonv2',
      limit: '40',
      bounded: '1',
      viewbox,
      extratags: '1',
      'accept-language': 'vi',
    });
    try {
      const response = await fetch(`${NOMINATIM_URL}?${params}`, {
        headers: { Accept: 'application/json', 'User-Agent': USER_AGENT },
        signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS),
      });
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      const rows = await response.json();
      anySuccess = true;
      for (const row of Array.isArray(rows) ? rows : []) {
        const latitude = Number(row.lat);
        const longitude = Number(row.lon);
        // viewbox là hình chữ nhật, giữ lại những nơi nằm trong bán kính thật
        if (distanceMeters(lat, lng, latitude, longitude) > radius) continue;
        elements.push({
          type: row.osm_type,
          id: row.osm_id,
          lat: latitude,
          lon: longitude,
          tags: { ...(row.extratags || {}), name: row.name, [row.category]: row.type },
        });
      }
    } catch (err) {
      console.warn(`Nominatim (${term}) lỗi: ${err.message}`);
    }
  }
  return anySuccess ? elements : null;
}

// Lấy dữ liệu thô: Overpass trước, hỏng hết thì dùng Nominatim, vẫn hỏng thì báo lỗi 503.
async function fetchElements(lat, lng, radius) {
  const fromOverpass = await fetchFromOverpass(lat, lng, radius);
  if (fromOverpass) return fromOverpass;
  const fromNominatim = await fetchFromNominatim(lat, lng, radius);
  if (fromNominatim) return fromNominatim;
  throw new AppError('Không lấy được danh sách cơ sở y tế, vui lòng thử lại', 503);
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
    const elements = await fetchElements(lat, lng, radius);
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
