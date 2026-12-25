# API của SOS Care

Tài liệu tổng hợp mọi API của hệ thống. Nguồn thật là code trong `backend/src/` (file `routes.js` và các `*Routes.js`, `*Validation.js` của từng module). Khi sửa API, nhớ cập nhật file này.

- Địa chỉ gốc: `http://<host>:8081` (mặc định `http://localhost:8081`). App Flutter đổi bằng `--dart-define=API_URL=...`.
- Tổng cộng **32 endpoint REST** + 5 sự kiện Socket.IO + 3 topic MQTT.

## 1. Quy ước chung

**Xác thực**

| Kiểu | Cách gửi | Dùng cho |
|------|----------|----------|
| JWT (người dùng) | Header `Authorization: Bearer <token>` (field `token` trong phản hồi đăng nhập) | Mọi API của app, trừ nhóm "không cần đăng nhập" |
| Token thiết bị | Header `X-Device-Token: <DEVICE_TOKEN>` | 5 API của thiết bị. Nếu `DEVICE_TOKEN` trong `.env.production` để trống thì bỏ qua kiểm tra. Server thật đã đặt token (thiếu header thì 401); máy dev để trống |

Access token sống 30 phút. Refresh token sống 30 ngày (tick "Ghi nhớ đăng nhập") hoặc 1 ngày, và được xoay vòng mỗi lần đổi.

**Dạng phản hồi** (`backend/src/utils/response.js`), mọi API đều như nhau:

```json
{ "success": true, "data": { }, "message": "Thành công", "errors": null }
```

Khi lỗi: `success: false`, `data: null`, `errors` chứa chi tiết (ví dụ lỗi Joi). Một số API có thêm `meta` (phân trang).

**Mã lỗi hay gặp:** 400 (dữ liệu sai), 401 (chưa đăng nhập / token hết hạn / thiết bị không hợp lệ), 404 (không thấy), 409 (xung đột trạng thái), 503 (chưa gửi được lệnh tới thiết bị).

**Ghi chú:** tham số `:id` phải là số nguyên dương. Field lạ trong body bị bỏ (`stripUnknown`), nên không gửi được `role` khi đăng ký.

## 2. Tổng quan 32 endpoint

| # | Method | Đường dẫn | Đăng nhập | Mô tả ngắn |
|---|--------|-----------|-----------|------------|
| 1 | GET | `/health` | Không | Kiểm tra server còn sống |
| 2 | POST | `/api/auth/register` | Không | Đăng ký |
| 3 | POST | `/api/auth/login` | Không | Đăng nhập |
| 4 | POST | `/api/auth/google` | Không | Đăng nhập Google (email đã đăng ký) |
| 5 | POST | `/api/auth/refresh` | Không | Đổi refresh token lấy access token mới |
| 6 | POST | `/api/auth/logout` | Không | Huỷ refresh token |
| 7 | GET | `/api/auth/profile` | Có | Xem hồ sơ |
| 8 | PUT | `/api/auth/profile` | Có | Sửa hồ sơ |
| 9 | PUT | `/api/auth/avatar` | Có | Tải ảnh đại diện (multipart) |
| 10 | GET | `/api/relatives` | Có | Danh sách người thân |
| 11 | GET | `/api/relatives/:id` | Có | Chi tiết một người thân |
| 12 | POST | `/api/relatives` | Có | Thêm người thân |
| 13 | PUT | `/api/relatives/:id` | Có | Sửa người thân / danh bạ khẩn cấp |
| 14 | DELETE | `/api/relatives/:id` | Có | Xoá người thân |
| 15 | PUT | `/api/relatives/:id/avatar` | Có | Tải ảnh đại diện người thân (multipart) |
| 16 | POST | `/api/relatives/:id/siren` | Có | Bật/tắt còi từ xa |
| 17 | GET | `/api/relatives/:id/health` | Có | Số liệu sức khoẻ theo kỳ (app chưa gọi) |
| 18 | GET | `/api/alerts` | Có | Lịch sử cảnh báo |
| 19 | POST | `/api/alerts` | Có | Tạo cảnh báo thủ công |
| 20 | POST | `/api/alerts/mark-all-read` | Có | Đánh dấu tất cả đã đọc |
| 21 | PATCH | `/api/alerts/:id/acknowledge` | Có | Xác nhận đã xử lý |
| 22 | PATCH | `/api/alerts/:id/read` | Có | Đánh dấu đã đọc |
| 23 | GET | `/api/facilities/nearby` | Có | Tìm bệnh viện, phòng khám gần vị trí |
| 24 | POST | `/api/chat` | Có | Hỏi trợ lý AI |
| 25 | GET | `/api/chat/conversations` | Có | Danh sách cuộc trò chuyện |
| 26 | GET | `/api/chat/conversations/:id` | Có | Nội dung một cuộc trò chuyện |
| 27 | DELETE | `/api/chat/conversations/:id` | Có | Xoá cuộc trò chuyện |
| 28 | POST | `/api/sos` | Token thiết bị | Thiết bị gửi SOS |
| 29 | POST | `/api/events` | Token thiết bị | Thiết bị gửi sự kiện (té ngã, nhịp tim, SpO2) |
| 30 | POST | `/api/location` | Token thiết bị | Thiết bị gửi vị trí |
| 31 | POST | `/api/device/status` | Token thiết bị | Thiết bị gửi trạng thái (pin, nhịp tim, SpO2, nhiệt độ) |
| 32 | POST | `/api/device/battery` | Token thiết bị | Thiết bị gửi mức pin |

## 3. Chi tiết theo nhóm

### 3.1 Auth: `/api/auth`

| Endpoint | Body / dữ liệu gửi |
|----------|--------------------|
| `POST /register` | `email` (bắt buộc), `password` (6-72 ký tự, bắt buộc), `name`, `phone`, `remember` |
| `POST /login` | `email`, `password` (bắt buộc), `remember` (mặc định false) |
| `POST /google` | `idToken` (ID token do Google cấp trên app, bắt buộc), `remember` |
| `POST /refresh` | `refreshToken` (bắt buộc) |
| `POST /logout` | `refreshToken` (bắt buộc) |
| `GET /profile` | không có |
| `PUT /profile` | `name`, `phone`, `avatarUrl`. Không cho sửa email, password, role |
| `PUT /avatar` | multipart, file ảnh (tối đa 5MB) |

### 3.2 Người thân: `/api/relatives` (mọi route cần đăng nhập)

**Body tạo/sửa** (`POST /`, `PUT /:id`; khi sửa thì `name` không bắt buộc):

| Field | Kiểu | Ghi chú |
|-------|------|---------|
| `name` | chuỗi ≤255 | Bắt buộc khi tạo |
| `avatar` | chuỗi | Đường dẫn ảnh (gửi bản tương đối, không gửi cả host) |
| `age` | số nguyên 0-150 | |
| `address` | chuỗi | |
| `safeZoneRadius` | số 0-100000 | Bán kính vùng an toàn (mét) |
| `safeZoneLat`, `safeZoneLng` | số | Tâm vùng an toàn |
| `deviceElderlyId` hoặc `wearableDevice` | chuỗi | Mã thiết bị ghép với người thân (app gửi cả hai, giống nhau) |
| `contacts` | mảng | Mỗi phần tử: `name`, `phone` (bắt buộc), `relationship` |

**Còi từ xa** `POST /:id/siren`: body `{ "on": true | false }`. Backend gửi lệnh `ON` / `OFF` qua MQTT.
- 409 nếu người thân chưa ghép thiết bị, hoặc muốn bật còi mà thiết bị đang mất kết nối. Lệnh tắt luôn được gửi.
- 503 nếu backend chưa nối được broker MQTT.

**Sức khoẻ** `GET /:id/health`, query:

| Tham số | Giá trị | Mặc định |
|---------|---------|----------|
| `period` | `today`, `yesterday`, `last7`, `thisWeek`, `thisMonth`, `lastMonth`, `custom` | `thisWeek` |
| `from`, `to` | `YYYY-MM-DD`, bắt buộc khi `period=custom`, tối đa 92 ngày | |
| `date` | `YYYY-MM-DD`, coi ngày này là "hôm nay" (dùng cho test) | |
| `tzOffset` | số phút lệch UTC (Việt Nam = 420) | 420 |
| `metric` | `all`, `heartRate`, `spo2`, `temperature` | `all` |
| `compare` | `true` thì kèm kỳ trước để so sánh | false |
| `onlyAbnormal` | `true` thì trả danh sách các lần vượt ngưỡng | false |

### 3.3 Cảnh báo: `/api/alerts` (mọi route cần đăng nhập)

- `GET /?limit=100&offset=0`: `limit` 1-500 (mặc định 100), `offset` ≥ 0.
- `POST /` body tạo thủ công:

| Field | Kiểu | Ghi chú |
|-------|------|---------|
| `message` | chuỗi ≤500 | Bắt buộc |
| `type` | `sos`, `fall`, `vital`, `geofence`, `manual` | Mặc định `manual` |
| `urgency` | `critical`, `warning` | Mặc định `warning` |
| `relativeId` | số nguyên dương | |
| `locationName`, `latitude`, `longitude` | | |
| `timestamp` | ISO | Không gửi thì dùng giờ hiện tại |

- `POST /mark-all-read`, `PATCH /:id/acknowledge`, `PATCH /:id/read`: không có body.
- Khi xác nhận một cảnh báo SOS (`acknowledge`), backend gửi lệnh tắt còi về thiết bị.

### 3.4 Cơ sở y tế: `GET /api/facilities/nearby`

| Tham số | Ghi chú | Mặc định |
|---------|---------|----------|
| `lat`, `lng` | Bắt buộc | |
| `radius` | Mét, 500-10000 | 3000 |
| `emergencyOnly` | Chỉ lấy nơi có cấp cứu | false |
| `limit` | 1-20 | 10 |

Dữ liệu lấy từ OpenStreetMap qua Overpass API (3 máy chủ), hỏng hết thì dùng Nominatim, nên không cần key. Cả hai nguồn đều hỏng thì trả 503. Kết quả đã bỏ nha khoa, tiệm kính, thẩm mỹ, spa và xếp từ gần đến xa.

### 3.5 Chatbot AI: `/api/chat` (mọi route cần đăng nhập)

- `POST /` body: `message` (1-2000 ký tự, bắt buộc), `conversationId` (hỏi tiếp cuộc cũ; không gửi thì tạo cuộc mới), `history` (field của app bản cũ, chỉ dùng khi không có `conversationId`).
- `GET /conversations?q=&limit=50&offset=0`: `q` để tìm theo từ khoá, `limit` 1-100.
- `GET /conversations/:id`, `DELETE /conversations/:id`.
- Nhà cung cấp AI cấu hình bằng `AI_BASE_URL`, `AI_MODEL`, `AI_API_KEY` (mặc định Groq). Xem `CAU-HINH.md`.

### 3.6 Thiết bị (REST): gắn dưới `/api`, gửi kèm `X-Device-Token`

Field chung: `deviceId` (bắt buộc), `elderlyId` (mã người già, chính là `deviceCode`), `timestamp` ISO (bắt buộc).

| Endpoint | Field riêng |
|----------|-------------|
| `POST /api/sos` | `latitude`, `longitude` (bắt buộc), `type` = `SOS` |
| `POST /api/events` | `latitude`, `longitude`, `type` = `FALL_DETECTED` / `HEART_RATE_ALERT` / `SPO2_ALERT` (bắt buộc) |
| `POST /api/location` | `latitude`, `longitude` |
| `POST /api/device/status` | `batteryPercent` (0-100, bắt buộc), `heartRateBpm` (30-220), `spo2Percent` (0-100), `temperatureC` (30-45), `isOnline` |
| `POST /api/device/battery` | `batteryPercent` (0-100, bắt buộc) |

Phản hồi thành công: HTTP 201 với `{ id, timestamp }`. Nếu thiết bị chưa ghép với người thân nào thì vẫn trả 201 nhưng `delivered: false` và không tạo cảnh báo.

## 4. Realtime: Socket.IO

Cùng cổng 8081. App kết nối kèm `auth: { token: <token> }`. Không có token hoặc token sai vẫn kết nối được nhưng không vào phòng nào, nên không nhận cảnh báo. Mỗi tài khoản vào phòng `user:<id>`.

| Sự kiện | Khi nào | Dữ liệu chính |
|---------|---------|---------------|
| `sos:alert` | Có SOS (từ REST hoặc MQTT) | `alertId`, `relativeId`, `deviceId`, `type`, `message`, `latitude`, `longitude`, `timestamp` |
| `event:fall` | Thiết bị gửi `FALL_DETECTED` | Như trên |
| `event:heart_rate` | Thiết bị gửi `HEART_RATE_ALERT` hoặc `SPO2_ALERT` | Như trên |
| `device:location` | Có vị trí mới | `relativeId`, `elderlyId`, `latitude`, `longitude`, `timestamp` |
| `device:status` | Pin hoặc trạng thái kết nối thay đổi | `relativeId`, `elderlyId`, `batteryPercent`, `isOnline`, `timestamp` |

## 5. MQTT (hộp SOS ESP32 ↔ backend)

Backend subscribe khi có `DEVICE_MQTT_URL` (để trống thì tắt cầu nối). Tên topic cấu hình được (mặc định như bảng dưới). Chi tiết nối thiết bị xem `KET-NOI-THIET-BI.md`.

| Topic (mặc định) | Hướng | Nội dung |
|------------------|-------|----------|
| `esp32/sos/canhbao` | ESP32 → backend | JSON: `device_id`, `status` = `EMERGENCY_SOS`, `lat`, `lng`, `gps_fix` |
| `esp32/sos/vitri` | ESP32 → backend | JSON: `device_id`, `lat`, `lng`, `gps_fix`, `battery` (tuỳ chọn). Gửi mỗi 5 giây |
| `esp32/sos/lenh` | Backend → ESP32 | Chuỗi `ON` / `OFF` (bật/tắt còi), QoS 1, không retain |

Quy tắc xử lý:
- Tin `retained` bị bỏ qua, tin sai định dạng bị bỏ qua và ghi log.
- SOS lặp lại trong 30 giây chỉ tính là một lần.
- Thiết bị im lặng quá 30 giây thì được coi là mất kết nối (`device:status` với `isOnline: false`).
- `gps_fix: false` thì không dùng toạ độ.
- Hộp SOS hiện chỉ gửi SOS và vị trí qua MQTT. Té ngã và nhịp tim đi qua REST (`/api/events`, `/api/device/status`).

## 6. API bên ngoài đang dùng

| Dịch vụ | Dùng ở | Cấu hình |
|---------|--------|----------|
| Groq (chuẩn OpenAI-compatible) | Backend, chatbot | `AI_BASE_URL`, `AI_MODEL`, `AI_API_KEY` |
| Mosquitto (broker MQTT của dự án, TLS cổng 8883 ở bản chạy thật) | Backend + ESP32 | `DEVICE_MQTT_URL`. HiveMQ công cộng chỉ dùng khi demo |
| Google OAuth (`oauth2.googleapis.com/tokeninfo`) | Backend, kiểm tra `idToken` | `GOOGLE_CLIENT_ID` |
| Overpass API (OpenStreetMap), dự phòng Nominatim | Backend, tìm cơ sở y tế | `OVERPASS_URL`, `NOMINATIM_URL` (tuỳ chọn) |
| Nominatim, Photon | App, tra địa chỉ | Viết sẵn trong `address_service.dart` |
| MapTiler | App, ảnh bản đồ và tìm địa chỉ | `MAPTILER_KEY` (`--dart-define`) |
| Esri ArcGIS | App, ảnh vệ tinh | Viết sẵn trong `map_tiles.dart` |

## 7. Thử nhanh bằng PowerShell

```powershell
# Kiểm tra server
Invoke-RestMethod http://localhost:8081/health

# Đăng nhập, lấy token
$r = Invoke-RestMethod -Method Post http://localhost:8081/api/auth/login `
  -ContentType 'application/json' `
  -Body '{"email":"<email>","password":"<mật khẩu>"}'
$token = $r.data.token

# Gọi API cần đăng nhập
Invoke-RestMethod http://localhost:8081/api/relatives -Headers @{ Authorization = "Bearer $token" }
```
