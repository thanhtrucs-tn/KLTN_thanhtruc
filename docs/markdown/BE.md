# Backend SOS Care: tài liệu chi tiết

Tài liệu mô tả backend đang chạy thật trong `backend/`, viết từ việc đọc code (không chép từ tài liệu cũ). Danh sách endpoint và field nằm ở [API.md](API.md), file này tập trung vào **cách backend hoạt động**: cấu trúc, các luồng xử lý, dữ liệu, cấu hình, chạy và kiểm thử.

## 1. Tổng quan

| Mục | Giá trị |
|-----|---------|
| Ngôn ngữ / runtime | Node.js ≥ 20 (image Docker dùng `node:22-alpine`) |
| Framework | Express 4 |
| Cơ sở dữ liệu | PostgreSQL 16, truy cập bằng Sequelize 6, tạo bảng bằng migration |
| Realtime | Socket.IO 4 (chung cổng với REST, mặc định 8081) |
| Thiết bị | MQTT (thư viện `mqtt`) + REST |
| Xác thực | JWT (HS256) + refresh token xoay vòng, mật khẩu băm bcrypt |
| Kiểm tra dữ liệu | Joi |
| Bảo mật HTTP | helmet, cors, giới hạn upload ảnh bằng multer |
| Log | morgan (chỉ ghi method, đường dẫn, status, thời gian; không ghi query string) |

Backend là **một khối (monolith)** chia thành 7 module theo tính năng, không có microservice.

```
ESP32 (hộp SOS) ──MQTT──┐
                        ▼
Thiết bị / giả lập ─REST─► Backend (Express + Socket.IO) ──► PostgreSQL
                        │        │
                        │        └──► Groq (AI), Google (tokeninfo), Overpass / Nominatim (bệnh viện)
                        ▼
App Flutter ◄──Socket.IO── (phòng user:<id>)
App Flutter ──REST + JWT──► Backend
```

## 2. Cấu trúc thư mục

```
backend/
├─ src/
│  ├─ server.js            Điểm khởi động
│  ├─ app.js               Cấu hình Express (middleware, file tĩnh, route, lỗi)
│  ├─ routes.js            Gắn route của các module
│  ├─ config/              config.js, database.js, dbConfig.js, healthThresholds.js
│  ├─ middleware/          errorMiddleware, validateMiddleware, idParamMiddleware, uploadMiddleware
│  ├─ models/index.js      Nạp model + khai báo quan hệ giữa các bảng
│  ├─ sockets/             socketHandler.js
│  ├─ utils/               AppError, response, token
│  └─ modules/
│     ├─ auth/             Đăng ký, đăng nhập, Google, refresh token, hồ sơ
│     ├─ relative/         Người thân, danh bạ khẩn cấp, ảnh đại diện, còi từ xa
│     ├─ alert/            Cảnh báo
│     ├─ device/           Nhận dữ liệu thiết bị (REST + MQTT bridge)
│     ├─ facility/         Tìm bệnh viện gần đó
│     ├─ chat/             Chatbot AI + lịch sử
│     └─ health/           Số liệu sức khoẻ theo kỳ
├─ migrations/             11 file migration (sequelize-cli)
├─ mosquitto/config/       mosquitto.conf, acl, passwd (broker MQTT bản dev)
├─ mosquitto/prod/         mosquitto.conf, acl của server thật (passwd và certs chỉ có trên server)
├─ deploy/                 Caddyfile, gen-mqtt-certs.sh, test-overpass.sh, test-nominatim.sh
├─ web/                    bản web Flutter do Caddy phục vụ (chỉ có trên server, không đưa lên git)
├─ public/                 uploads/avatars (ảnh người dùng upload), simulator/ (trang giả lập nút SOS)
├─ scripts/                seedHealthHistory, setupMqttPasswords, tryFacilities
├─ tests/                  unit/ (7 file) và e2e.js (64 ca)
├─ Dockerfile, docker-compose.yml, docker-compose.prod.yml, .sequelizerc, .env.dev (file mẫu), .env.production
```

Mỗi module thường có đủ bộ: `*Routes.js` (khai báo đường dẫn), `*Validation.js` (Joi), `*Controller.js` (xử lý), thêm model Sequelize và service nếu cần.

## 3. Khởi động server

`src/server.js` chạy theo thứ tự:

1. Nạp `config.js` đầu tiên, vì file này đọc `.env.production` và kiểm tra biến bắt buộc (`PORT`, `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `JWT_SECRET`). **Thiếu biến nào thì dừng và báo tên biến đó.**
2. `testConnection()`: kết nối PostgreSQL. Không được thì thoát luôn (`process.exit(1)`), không mở server nửa vời.
3. `purgeExpired()`: xoá refresh token đã hết hạn quá 7 ngày. Lỗi ở bước này chỉ ghi log, không chặn khởi động.
4. Tạo HTTP server từ Express, gắn Socket.IO vào cùng server (`initSocket`), `listen` cổng `PORT`.
5. `startMqttBridge()`: nghe tin từ ESP32. Nếu `DEVICE_MQTT_URL` để trống thì bỏ qua, không lỗi.
6. Đăng ký xử lý `SIGTERM` / `SIGINT`: đóng Socket.IO (kéo theo HTTP server) và đóng kết nối DB, rồi thoát. Quá 8 giây thì ép thoát. Nhờ đó `docker compose down` tắt gọn thay vì bị kill sau 10 giây.

## 4. Chuỗi middleware của mỗi request

Thứ tự trong `app.js` (có chủ đích):

1. `/uploads` (ảnh đại diện) và `/simulator` (trang giả lập SOS) đặt **trước helmet** để helmet không chặn việc tải ảnh và kết nối WebSocket tới broker.
2. `helmet()`, `cors()`, `express.json()`, `morgan`.
3. `routes.js` gắn các nhóm `/api/...` và `/health`.
4. Không route nào khớp thì trả 404 `Không tìm thấy đường dẫn`.
5. `errorMiddleware` luôn nằm cuối.

Trong từng route, chuỗi thường là: `authMiddleware` (hoặc `deviceAuthMiddleware`) → `idParam` (kiểm tra `:id`) → `validate(schema)` → controller.

- **`validate(schema, source)`**: kiểm tra `body` hoặc `query` bằng Joi, báo hết lỗi một lần (`abortEarly: false`), **bỏ field lạ** (`stripUnknown`), rồi thay dữ liệu gốc bằng bản đã làm sạch (đổi kiểu, thêm giá trị mặc định). Nhờ `stripUnknown` mà client không gửi lén được `role` khi đăng ký.
- **`idParam`**: chỉ nhận số nguyên dương ≤ 2147483647, chặn `abc` ngay từ đầu để PostgreSQL không báo lỗi 500. Cũng nhờ vậy `req.params.id` luôn an toàn khi ghép vào tên file.
- **`errorMiddleware`**: gom mọi lỗi về một dạng, xem mục 9.

## 5. Xác thực và phiên đăng nhập

### 5.1 Mật khẩu
- Băm bằng bcrypt, 10 vòng. Tài khoản cũ băm 12 vòng vẫn đăng nhập được vì số vòng nằm trong chuỗi hash.
- Đăng nhập sai email và sai mật khẩu dùng **chung một thông báo** (`Email hoặc mật khẩu không đúng`). Khi email không tồn tại, server vẫn băm so với một hash giả (`DUMMY_HASH`) để thời gian phản hồi không tiết lộ email nào đã đăng ký.
- Cột `password_hash` bị loại khỏi mọi truy vấn User theo mặc định (`defaultScope`). Chỉ lúc đăng nhập mới dùng `User.scope('withPassword')`. Nhờ vậy không lỡ trả mật khẩu ra API.
- Đăng ký luôn ép `role = 'caregiver'`, không đọc role từ client.

### 5.2 Hai loại token

| | Access token | Refresh token |
|---|---|---|
| Dạng | JWT HS256, payload `{id, email, role}` | Chuỗi ngẫu nhiên 48 byte (base64url), **không phải JWT** |
| Hạn | 30 phút (`JWT_EXPIRES_IN`) | 30 ngày nếu tick "Ghi nhớ", 1 ngày nếu không (`REFRESH_TOKEN_DAYS`, `REFRESH_TOKEN_DAYS_SHORT`) |
| Lưu ở server | Không lưu | Chỉ lưu bản băm SHA-256 trong bảng `refresh_tokens` |
| Thu hồi | Không thu hồi được (nên để ngắn) | Thu hồi được ngay |

### 5.3 Xoay vòng refresh token (`refreshTokenService.js`)
Mỗi lần gọi `POST /api/auth/refresh`:
1. Tìm token theo bản băm. Không thấy thì 401.
2. **Token đã bị thu hồi mà vẫn được đem ra dùng** nghĩa là có thể bị đánh cắp, nên server thu hồi **cả chuỗi phiên** (cùng `family_id`) rồi trả 401.
3. Hết hạn hoặc user không còn thì 401.
4. Thu hồi token cũ bằng câu `UPDATE ... WHERE revoked_at IS NULL`. Nếu hai request refresh đến cùng lúc, chỉ một request thắng, request còn lại bị 401.
5. Cấp token mới cùng `family_id`, tính lại hạn (phiên trượt).

Mọi lý do thất bại đều trả **cùng một thông báo** 401 để không lộ chi tiết. `logout` chỉ thu hồi token và không báo lỗi nếu token không tồn tại, nên gọi nhiều lần vẫn ổn.

### 5.4 Đăng nhập Google (`googleTokenService.js`)
- App gửi `idToken` do Google cấp. Backend gọi `oauth2.googleapis.com/tokeninfo` để Google tự kiểm tra chữ ký và hạn, nên không cần thêm thư viện hay tự tải khoá công khai.
- Chấp nhận khi: `aud` đúng `GOOGLE_CLIENT_ID`, `iss` là Google, `email_verified = true`, có email.
- **Google chỉ để đăng nhập**: email phải đã đăng ký bằng form, nếu chưa thì 404 `Email này chưa có tài khoản, hãy đăng ký`. Không tự tạo tài khoản.
- Lỗi: 503 nếu server chưa có `GOOGLE_CLIENT_ID`, 502 nếu không nối được Google, 401 nếu token sai.

### 5.5 `authMiddleware`
Đọc `Authorization: Bearer <token>`, kiểm tra bằng `verifyToken`, gán `req.user = {id, email, role}`. Token sai hoặc hết hạn thì `errorMiddleware` đổi thành 401 (`Token không hợp lệ` / `Phiên đăng nhập đã hết hạn`). App Flutter bắt 401 để tự đăng xuất hoặc làm mới phiên.

### 5.6 Xác thực thiết bị (`deviceAuthMiddleware`)
Thiết bị gửi header `X-Device-Token`. Server so sánh bằng `timingSafeEqual` trên hai bản băm SHA-256 để không dò được token qua thời gian phản hồi. **Nếu `DEVICE_TOKEN` để trống thì bỏ qua kiểm tra** (server thật đã đặt từ 17/12/2026; máy dev để trống, xem mục 14).

### 5.7 Phân quyền theo chủ sở hữu
Mọi truy vấn dữ liệu người dùng đều lọc theo `userId = req.user.id` (`findOwnRelative`, `findOwnAlert`, `findOwnConversation`). Truy cập dữ liệu của tài khoản khác sẽ nhận **404** thay vì 403, để không lộ việc bản ghi có tồn tại.

## 6. Luồng nghiệp vụ

### 6.1 Luồng SOS từ hộp ESP32 (MQTT)
1. ESP32 publish JSON lên `esp32/sos/canhbao` (`device_id`, `status: "EMERGENCY_SOS"`, `lat`, `lng`, `gps_fix`).
2. `mqttBridge` nhận tin. Bỏ qua tin `retain` (tin cũ broker giữ lại), bỏ qua tin sai định dạng (ghi log).
3. Kiểm tra bằng Joi, lấy toạ độ. **`gps_fix: false` thì không dùng toạ độ** (toạ độ lúc này chỉ là mặc định).
4. `findOrCreateDevice`: tìm thiết bị theo mã, chưa có thì tạo mới (chưa ghép ai). Cập nhật `lastSeenAt`.
5. `findOwner`: tìm người thân đang ghép với thiết bị này và tài khoản đang theo dõi. **Nếu chưa ghép thì dừng**, chỉ ghi log, không tạo cảnh báo.
6. **Chống trùng**: nếu cùng thiết bị đã có SOS chưa xác nhận trong 30 giây gần nhất thì bỏ qua (nhấn nút nhiều lần chỉ tính một).
7. Tạo bản ghi `alerts` (`type: sos`, `urgency: critical`, message dạng `SOS khẩn cấp: <tên người thân>`).
8. `emitToUser(userId, 'sos:alert', {...})` đẩy tới mọi thiết bị đang đăng nhập tài khoản đó.
9. App nhận sự kiện và hiện thông báo.

Khi người dùng bấm **xác nhận** cảnh báo (`PATCH /api/alerts/:id/acknowledge`): đặt `acknowledged` và `read` cùng là true, và nếu là SOS có `deviceId` thì `stopSiren()` gửi `OFF` về hộp để tắt còi.

### 6.2 Luồng vị trí và trạng thái kết nối (MQTT)
- ESP32 gửi `esp32/sos/vitri` mỗi 5 giây (`device_id`, `lat`, `lng`, `gps_fix`, `battery` tuỳ chọn).
- Mỗi tin: đánh dấu thiết bị **online** (`setOnline`), lưu pin nếu có, và đặt lại hẹn giờ 30 giây (`offlineTimers`, mỗi thiết bị một hẹn giờ).
- Nếu **im lặng quá 30 giây** thì hẹn giờ nổ: ghi trạng thái **offline** và đẩy `device:status {isOnline:false}`.
- `setOnline` chỉ ghi DB khi có thay đổi (trạng thái hoặc pin), để không thêm một dòng mỗi 5 giây.
- Có GPS thì lưu `locations` và đẩy `device:location`.
- Pin không có trong tin thì giữ mức pin đã biết gần nhất.

### 6.3 Luồng thiết bị qua REST
Năm API `/api/sos`, `/api/events`, `/api/location`, `/api/device/status`, `/api/device/battery` dùng chung các bước `resolveDevice` (tìm hoặc tạo thiết bị, cập nhật `lastSeenAt`, tìm chủ sở hữu).

| API | Việc làm | Sự kiện socket |
|-----|----------|----------------|
| `/api/sos` | Tạo alert `sos` / `critical` | `sos:alert` |
| `/api/events` | `FALL_DETECTED` → alert `fall` / `critical`. `HEART_RATE_ALERT`, `SPO2_ALERT` → alert `vital` / `warning` | `event:fall`, `event:heart_rate` |
| `/api/location` | Lưu `locations` | `device:location` |
| `/api/device/status` | Lưu `device_statuses` (pin, nhịp tim, SpO2, nhiệt độ, online) | `device:status` |
| `/api/device/battery` | Lưu dòng trạng thái mới chỉ cập nhật pin, **giữ nguyên** nhịp tim, SpO2, nhiệt độ, online lấy từ dòng gần nhất | `device:status` |

Điểm đáng chú ý:
- Thiết bị **chưa ghép** với người thân: vẫn trả 201 nhưng `delivered: false` và không tạo cảnh báo, không đẩy socket.
- `/api/device/status` không gửi `isOnline` thì giữ trạng thái cũ (lần đầu coi là online), để một gói thiếu field không biến thiết bị đang offline thành online.
- `touchLastSeen` chỉ dời mốc **về phía trước**, gói tin đến trễ không làm `lastSeenAt` lùi lại.
- Mã thiết bị lấy từ `elderlyId` hoặc `deviceId`.

### 6.4 Còi từ xa (`POST /api/relatives/:id/siren`)
1. Tìm người thân của chính tài khoản. Chưa ghép thiết bị thì 409.
2. Muốn **bật** còi: trạng thái mới nhất của thiết bị phải đang online, nếu không thì 409 `Thiết bị đang mất kết nối`. Lệnh **tắt** thì luôn được gửi.
3. `setSiren(on)` publish `ON` / `OFF` lên `esp32/sos/lenh` (QoS 1, **không retain**, để thiết bị không nhận lại lệnh cũ mỗi lần nối lại).
4. Chưa nối được broker thì 503.

### 6.5 Quản lý người thân (`relativeController`)
- Một người thân có: thông tin cơ bản, vùng an toàn (`safeZoneLat/Lng/Radius`, mặc định bán kính 500 m), danh sách liên hệ khẩn cấp và tối đa một thiết bị.
- **Tạo người thân** chạy trong một **transaction**: tạo người, tạo liên hệ, ghép thiết bị. Ghép thiết bị bị từ chối (409) thì người thân cũng không bị tạo dở dang.
- **Sửa**: app gửi cả danh sách `contacts` mỗi lần, nên server xoá hết liên hệ cũ rồi tạo lại. Không gửi `contacts` thì không đụng tới.
- **Ghép thiết bị** (`pairDevice`): `deviceElderlyId` hoặc `wearableDevice` đều được. Không gửi thì giữ nguyên, `''` hoặc `null` thì bỏ ghép, chuỗi khác thì ghép. Nếu thiết bị đang ghép với người khác thì 409 `Thiết bị đã được ghép với người khác`. Mỗi người chỉ ghép được một thiết bị, và mỗi thiết bị chỉ thuộc một người.
- **Xoá**: `ON DELETE CASCADE` xoá liên hệ và cảnh báo, thiết bị chuyển về "chưa ghép" (`SET NULL`), và file ảnh đại diện do chính tài khoản upload cũng bị xoá.
- Mỗi người thân trả kèm `latestLocation` và `latestStatus` (truy vấn song song `Promise.all`).
- **Ảnh đại diện**: luôn lưu dạng đường dẫn tương đối `/uploads/avatars/...`. Nếu app cũ gửi URL tuyệt đối `http://localhost:8081/uploads/...` thì cắt bỏ phần host, để ảnh không hỏng khi đổi host hoặc cổng. URL ảnh ngoài mạng giữ nguyên.

### 6.6 Upload ảnh (`uploadMiddleware`)
- Field multipart tên `avatar`, tối đa **5 MB**, một file.
- Đuôi file lấy từ **MIME** (danh sách cho phép: jpeg, png, webp, gif, bmp, heic, heif, tiff, avif), không lấy tuỳ ý từ tên file, để không ai up được `.html` hoặc `.js` rồi mở lại từ `/uploads`. **Cố ý không nhận SVG** vì có thể chứa script.
- Một số trình chọn ảnh Android gửi `application/octet-stream`, vẫn nhận nếu đuôi tên file là ảnh.
- Tên file: `<userId>_<relativeId>_<thời gian>.<đuôi>`, hoặc `<userId>_me_...` cho ảnh của chính tài khoản. Tiền tố `userId` để lúc xoá ảnh cũ kiểm tra được file có phải của đúng tài khoản không.
- Upload xong mà lưu DB lỗi thì xoá file vừa up, không để rác trên đĩa.

### 6.7 Cảnh báo (`alertController`)
- `GET /api/alerts` trả danh sách mới nhất trước, kèm `meta.unread` (tổng số chưa đọc của tài khoản).
- Tạo cảnh báo thủ công: nếu có `relativeId` thì người đó phải thuộc tài khoản, không thì 404.
- Cột `read` trong JSON được lưu ở cột `is_read` trong DB, vì `read` trùng từ khoá SQL.

### 6.8 Tìm bệnh viện gần đó (`facilityService`)
1. Gọi Overpass API (OpenStreetMap), thử lần lượt 3 máy chủ, bằng truy vấn tìm `amenity=hospital|clinic` và `healthcare=hospital|centre|clinic` quanh toạ độ, trong bán kính cho trước. Bệnh viện thường được vẽ là vùng (way) nên dùng `out center`. Truy vấn không giới hạn số lượng, vì Overpass cắt theo id chứ không theo khoảng cách, dễ làm mất nơi gần nhất.
2. Chuẩn hoá: bỏ nơi không có tên và nơi không giúp được khi cấp cứu (tiệm kính, nha khoa, thẩm mỹ, spa; cơ sở đa khoa hoặc ghi rõ có cấp cứu thì vẫn giữ), tính khoảng cách đường chim bay (công thức Haversine), ước tính thời gian đi xe máy (tốc độ 25 km/h, tối thiểu 1 phút), ghép địa chỉ từ tag `addr:*`, lấy số điện thoại và giờ mở cửa nếu có.
3. `hasEmergency`: coi **bệnh viện là có cấp cứu**, trừ khi OSM ghi rõ `emergency=no`, vì dữ liệu OSM ở Việt Nam ít khi gắn `emergency=yes`.
4. Bỏ trùng theo tên (giữ nơi gần hơn), sắp gần đến xa, tối đa 20.
5. **Cache 24 giờ** theo khoá `lat,lng,radius` (toạ độ làm tròn 3 chữ số, khoảng 100 m). Lọc `emergencyOnly` làm **sau** khi lấy cache, nên một lần gọi Overpass dùng được cho cả hai chế độ.
6. Mỗi lần gọi chờ tối đa 4 giây; quá 8 giây thì không thử thêm máy chủ Overpass nào nữa. Overpass hỏng hết thì chuyển sang **Nominatim** (2 lần gọi, cách nhau 1,1 giây). Cả hai đều hỏng mới trả 503 `Không lấy được danh sách cơ sở y tế, vui lòng thử lại`. App chờ tối đa 15 giây nên không tăng các mốc này.

Cache nằm trong bộ nhớ của tiến trình, nên khởi động lại server là mất.

### 6.9 Chatbot AI (`aiService`, `chatController`)
- Gọi `POST {AI_BASE_URL}/chat/completions` theo chuẩn OpenAI-compatible. Đổi Groq, OpenAI hay Ollama chỉ cần đổi `AI_BASE_URL`, `AI_MODEL`, `AI_API_KEY`, không sửa code.
- Thiếu `AI_API_KEY` (và `AI_BASE_URL` không phải localhost) thì `/api/chat` trả 503, **phần còn lại của server vẫn chạy bình thường**.
- Timeout `AI_TIMEOUT_MS` (mặc định 12 giây, cố ý nhỏ hơn 15 giây app chờ). Quá hạn thì 504, không nối được thì 502, nhà cung cấp trả 429 thì 429 `AI đang quá tải`, lỗi khác thì 502. Chi tiết lỗi chỉ ghi log ở server, không đưa về app vì có thể chứa thông tin về key.
- **System prompt** nằm trong `chatController.js`: trợ lý của SOS Care, trả lời tiếng Việt ngắn gọn, **không chẩn đoán, không kê đơn**, có dấu hiệu nguy hiểm thì khuyên gọi 115, không biết thì nói thẳng là không biết. Quy ước định dạng: `**đậm**`, danh sách đánh số, và bọc `==...==` cho cụm cần tô đỏ (tối đa 2 lần mỗi câu trả lời, mỗi cụm dưới 12 chữ). App tự hiển thị các ký hiệu này.
- **Ngữ cảnh**: lấy 10 tin gần nhất của cuộc trò chuyện từ DB (`HISTORY_LIMIT = 10`). Nếu client không gửi `conversationId` thì dùng `history` client gửi (tương thích app bản cũ).
- **Phát hiện câu trả lời bị cắt** (`isTruncated`): `finish_reason = length`, còn dấu `**` hoặc `==` chưa đóng, hoặc kết thúc giữa câu dài không có dấu câu. Bị cắt thì **hỏi lại một lần** với `max_tokens` lớn hơn (900 → 1500). Lần hai vẫn cụt thì trả bản dài hơn kèm `truncated: true`.
- **Chỉ lưu vào lịch sử khi AI trả lời trọn vẹn**, trong một transaction (tạo cuộc trò chuyện nếu mới, lưu cặp tin user và assistant). Câu trả lời bị cắt vẫn hiện cho người dùng nhưng không lưu, để lịch sử không có câu hỏi mồ côi hay câu trả lời thiếu.
- Tiêu đề cuộc trò chuyện = câu hỏi đầu tiên (gộp khoảng trắng, dài quá 60 ký tự thì cắt ở ranh giới từ và thêm `…`).
- Danh sách lịch sử: tìm theo `q` trong tiêu đề **và** nội dung tin nhắn bằng `ILIKE` (đã thoát `%`, `_`, `\` để gõ "50%" không thành ký tự đại diện). Mỗi dòng trả thêm `preview` (300 ký tự đầu câu trả lời cuối), `messageCount`, và `hasWarning` (AI từng dùng `==...==`).
- Hiện chatbot **chưa đọc dữ liệu người thân** của người dùng, chỉ trả lời kiến thức chung.

### 6.10 Theo dõi sức khoẻ (`healthService`, `healthController`)
- `GET /api/relatives/:id/health` tổng hợp từ bảng `device_statuses` của thiết bị đang ghép với người thân đó.
- **Kỳ xem**: `today`, `yesterday`, `last7`, `thisWeek` (thứ hai đến chủ nhật), `thisMonth`, `lastMonth`, `custom` (tối đa 92 ngày). Kỳ trước để so sánh được tính tự động (cùng độ dài, liền trước).
- **Múi giờ**: app gửi `tzOffset` (phút lệch UTC, Việt Nam = 420) để chia giờ và ngày đúng giờ địa phương.
- **Độ chi tiết tự chọn theo độ dài kỳ**: ≤ 2 ngày thì theo giờ, ≤ 10 ngày thì theo ngày, dài hơn thì theo tuần.
- Tính toán trong PostgreSQL (`sum`, `count`, `min`, `max` kèm `count(*) FILTER (WHERE vượt ngưỡng)`), các phần thuần tính toán ngày tháng nằm riêng trong `healthService.js` để unit test.
- **Ngưỡng bất thường chỉ khai báo ở một nơi**: `config/healthThresholds.js` (nhịp tim < 50 hoặc > 120 bpm; SpO2 < 92 %; nhiệt độ ≥ 37.5 °C). SQL lọc, nhãn tô đỏ và bảng ngưỡng API trả về cho app đều sinh từ file này, app không tự đặt ngưỡng riêng. Muốn chỉnh ngưỡng chỉ sửa file đó.
- `abnormalReadings` tối đa 500 dòng. Mỗi chỉ số vượt ngưỡng ở một lần đo tính là một lần.
- **Lưu ý:** theo chú thích trong code, app Flutter **hiện chưa gọi API này** (màn Sức khoẻ trong app đang mô phỏng số bước chân). API đã có và có test, nhưng chưa nối vào giao diện.

## 7. Realtime: Socket.IO

- Chung server và cổng với REST. Mỗi tài khoản vào phòng `user:<id>`.
- Token đọc từ `socket.handshake.auth.token` (hoặc header `Authorization`), **không đọc `?token=` trên URL** vì URL hay bị ghi vào log của proxy.
- Token thiếu hoặc sai **vẫn cho kết nối** nhưng không vào phòng nào (không nhận được cảnh báo). Cố ý không từ chối vì app kết nối một lần lúc mở (chưa đăng nhập) và một lần sau khi đăng nhập, từ chối sẽ làm app báo lỗi realtime liên tục.
- `emitToUser(userId, event, payload)` gửi tới phòng của tài khoản. Không có `userId` (thiết bị chưa ghép) thì không gửi cho ai.
- Danh sách sự kiện và payload xem [API.md](API.md) mục 4.

## 8. Dữ liệu (PostgreSQL)

10 bảng, tạo bằng 11 migration (migration cuối làm `battery_percent` cho phép null). Sequelize dùng `underscored: true` (thuộc tính camelCase ↔ cột snake_case) và tự thêm `created_at`, `updated_at`.

| Bảng | Mô tả | Khoá ngoại và xoá |
|------|-------|-------------------|
| `users` | Tài khoản (`email` duy nhất, `role` là `admin` hoặc `caregiver`) | |
| `refresh_tokens` | Phiên đăng nhập: `token_hash` duy nhất, `family_id`, `remember`, `expires_at`, `revoked_at`, `user_agent` | `user_id` → users, CASCADE |
| `relatives` | Người thân: tên, tuổi, địa chỉ, ảnh, vùng an toàn | `user_id` → users, CASCADE |
| `emergency_contacts` | Danh bạ khẩn cấp: tên, số điện thoại, quan hệ | `relative_id` → relatives, CASCADE |
| `devices` | Thiết bị: `device_code` duy nhất, `status` (`active`/`inactive`/`lost`), `last_seen_at` | `relative_id` → relatives, **unique**, SET NULL |
| `locations` | Vị trí GPS theo thời gian (bảng tăng liên tục, không có `updated_at`) | `device_id` → devices |
| `device_statuses` | Pin, nhịp tim, SpO2, nhiệt độ, online. Chỉ mục `(device_id, timestamp)` | `device_id` → devices, CASCADE |
| `alerts` | Cảnh báo: `type`, `urgency`, `message`, vị trí, `acknowledged`, `is_read`. Chỉ mục `(user_id, timestamp)` | `user_id` CASCADE, `relative_id` CASCADE, `device_id` SET NULL |
| `chat_conversations` | Cuộc trò chuyện AI. Chỉ mục `(user_id, updated_at)` | `user_id` → users, CASCADE |
| `chat_messages` | Tin nhắn (`role`: user hoặc assistant). Chỉ mục `(conversation_id, id)` | `conversation_id` → chat_conversations, CASCADE |

Quan hệ chính: `User 1─n Relative 1─n EmergencyContact`, `Relative 1─1 Device 1─n Location / DeviceStatus`, `User 1─n Alert`, `User 1─n ChatConversation 1─n ChatMessage`.

Ghi chú thiết kế:
- Xoá người thân thì xoá cảnh báo của người đó, nhưng xoá thiết bị vẫn giữ cảnh báo cũ (`SET NULL`).
- `device_statuses.battery_percent` cho phép null: thiết bị chưa đo được pin vẫn lưu được trạng thái kết nối.
- `timestamp` là lúc **thiết bị đo**, khác `created_at` là lúc server lưu.

## 9. Xử lý lỗi

Mọi controller bọc `try/catch` và gọi `next(err)`, `errorMiddleware` đổi về một dạng duy nhất `{success:false, data:null, message, errors}`:

| Lỗi | Mã | Ghi chú |
|-----|----|---------|
| `AppError` do code chủ động ném | theo `statusCode` | Lỗi có chủ đích (404, 409...) |
| Body JSON hỏng | 400 | |
| Joi không hợp lệ | 400 | Kèm danh sách `{field, message}` |
| Trùng giá trị cột unique | 409 | Ví dụ email đã tồn tại |
| Sai rule model, khoá ngoại không tồn tại, sai kiểu cột | 400 | |
| Body quá lớn | 413 | |
| JWT hết hạn hoặc sai | 401 | |
| Upload ảnh sai hoặc quá 5 MB | 400 | `Ảnh vượt quá 5MB` |
| Lỗi không lường trước | 500 | Ở production chỉ trả thông báo chung, không lộ chi tiết |

## 10. Cấu hình (`config.js`)

Giá trị thật nằm trong file môi trường, xem hướng dẫn ở [CAU-HINH.md](CAU-HINH.md).

| Nhóm | Biến | Ghi chú |
|------|------|---------|
| Server | `PORT` (bắt buộc), `NODE_ENV`, `CORS_ORIGIN` (mặc định `*`) | |
| Database | `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD` (bắt buộc) | Dùng chung cho app và sequelize-cli |
| JWT | `JWT_SECRET` (bắt buộc), `JWT_EXPIRES_IN`, `REFRESH_TOKEN_DAYS`, `REFRESH_TOKEN_DAYS_SHORT` | Mặc định 30m, 30 ngày, 1 ngày |
| Thiết bị | `DEVICE_TOKEN` | Trống = không kiểm tra. Server thật đã đặt, máy dev để trống |
| MQTT | `DEVICE_MQTT_URL`, `MQTT_TOPIC_ALERT`, `MQTT_TOPIC_LOC`, `MQTT_TOPIC_CMD` | Trống `DEVICE_MQTT_URL` = tắt cầu nối |
| Google | `GOOGLE_CLIENT_ID` | Không phải bí mật, không cần client secret |
| AI | `AI_BASE_URL`, `AI_API_KEY`, `AI_MODEL`, `AI_TIMEOUT_MS` | Mặc định Groq, `llama-3.3-70b-versatile`, 12000 ms |
| Cơ sở y tế | `OVERPASS_URL` (nhiều địa chỉ cách nhau bằng dấu phẩy), `NOMINATIM_URL` | Tuỳ chọn |

**Cần lưu ý:**
- `config.js` **luôn nạp `.env.production`**, và các script npm cũng dùng `--env-file .env.production`. Còn `.env.dev` hiện chỉ là file mẫu (chú thích trong file ghi "chép thành `.env.dev`", nhưng code không đọc nó). `CLAUDE.md` đã sửa cho khớp; chú thích đầu `mosquitto.conf` và `.env.dev` đã đổi sang `.env.production`.
- Backend nối MQTT bằng **`DEVICE_MQTT_URL`**. Biến `MQTT_URL` chỉ được `docker-compose.yml` đặt cho container (`mqtt://mosquitto:1883`) nhưng **`config.js` không đọc**. Các biến `MQTT_USERNAME`, `MQTT_PASSWORD` cũng không được code backend dùng (hàm `mqtt.connect(url)` chỉ nhận URL). Mosquitto cục bộ trong Docker bắt buộc đăng nhập (`allow_anonymous false`), nên muốn cầu nối dùng broker này thì cần đưa thông tin đăng nhập vào URL hoặc bổ sung code. Hiện cầu nối nghe broker nào là tuỳ giá trị `DEVICE_MQTT_URL`, xem `KET-NOI-THIET-BI.md`.

## 11. Chạy và triển khai

### 11.1 Docker (cách dùng hằng ngày)
`docker-compose.yml` (tên project `sos-care`) chạy 3 service:

| Service | Container | Cổng | Ghi chú |
|---------|-----------|------|---------|
| `postgres` | `sos-care-db` | `127.0.0.1:${DB_PORT}` → 5432 (hiện dùng 5433) | Chỉ mở cho máy thật. Dữ liệu ở volume `sos-care-postgres-data`. Có healthcheck `pg_isready` |
| `mosquitto` | `sos-care-mqtt` | 1883 (MQTT), 9001 (MQTT qua WebSocket) | Cấu hình ở `mosquitto/config`. Bắt buộc đăng nhập, phân quyền topic bằng `acl` |
| `backend` | `sos-care-api` | `${PORT}` (8081) | Đợi Postgres và Mosquitto healthy rồi mới chạy. Healthcheck gọi `/health` |

- Lệnh khởi động của backend: `npx sequelize-cli db:migrate && exec npx nodemon -L src/server.js`. Tức **migration tự chạy mỗi lần container khởi động**, rồi mới mở server. `-L` (legacy watch) bắt buộc trên Windows để nodemon thấy file đổi qua volume.
- Thư mục `src`, `migrations`, `seeders`, `public` được gắn từ máy vào container, nên sửa code là nodemon tự chạy lại, và ảnh upload nằm ngoài container (xoá container không mất ảnh).
- Dockerfile: build theo `NODE_ENV`. Mặc định cài cả nodemon, `--build-arg NODE_ENV=production` thì chỉ cài thư viện chạy thật. Chạy bằng user `node` (không dùng root).

### 11.2 Lệnh npm (`cd backend`)

| Lệnh | Việc làm |
|------|----------|
| `npm run docker:up` | Build và chạy cả 3 service, đợi healthy |
| `npm run docker:down` | Tắt (dữ liệu vẫn giữ) |
| `npm run docker:logs` | Xem log backend |
| `npm run docker:reset` | Tắt và **xoá sạch volume DB** |
| `npm run docker:migrate` | Chạy migration trong container |
| `npm run db:up` | Chỉ chạy PostgreSQL (để chạy `npm run dev` ngoài Docker) |
| `npm run db:migrate` / `db:migrate:undo` / `db:create` | Migration bằng sequelize-cli |
| `npm run dev` | Chạy bằng nodemon (ngoài Docker) |
| `npm run mqtt:up` / `mqtt:logs` / `mqtt:setup` / `mqtt:sub` | Điều khiển broker Mosquitto, đặt mật khẩu, nghe thử `esp32/#` |
| `npm run seed:health` | Tạo dữ liệu sức khoẻ mẫu |
| `npm run try:facilities` | Thử nhanh việc tìm bệnh viện |

### 11.3 Mosquitto và phân quyền topic (`acl`)
- User `backend`: đọc `esp32/#` và `$SYS/#` (healthcheck), chỉ ghi được `esp32/sos/lenh`.
- User `SOS_BOX_01` (hộp SOS): chỉ ghi `esp32/sos/canhbao` và `esp32/sos/vitri`, chỉ đọc `esp32/sos/lenh`. Muốn thêm hộp mới thì tạo user trong `passwd` và thêm một mục như vậy.

### 11.4 Trang giả lập nút SOS
Mở `http://localhost:8081/simulator/` (file `public/simulator/index.html`), kết nối broker qua WebSocket để thử luồng SOS khi chưa có hộp thật.

### 11.5 Bản chạy thật (server AWS)
Chạy `docker-compose.yml` chồng `docker-compose.prod.yml` (`npm run docker:prod:up`). Khác bản dev: không gắn `./src`, chạy `node` trực tiếp từ image (nên sửa code phải `--build`); không mở cổng PostgreSQL; thêm container `sos-care-web` (Caddy) lo HTTPS cho web và `api.<tên miền>` (phía trước còn có Cloudflare); Mosquitto dùng `mosquitto/prod` và mở cổng 8883 (TLS); ảnh upload nằm trong volume `sos-care-uploads`; đặt `NODE_OPTIONS` ép IPv4. Quy trình đưa bản mới lên: [TRIEN-KHAI-SERVER.md](TRIEN-KHAI-SERVER.md).

## 12. Kiểm thử

| Loại | Cách chạy | Phạm vi |
|------|-----------|---------|
| Unit | `npm run test:unit` (dùng `node --test`) | 7 file, 56 test: `facilityService`, `facilityRoute`, `chat`, `health`, `refreshToken`, `googleToken`, `mqttBridge` |
| E2E | `npm run test:e2e` | `tests/e2e.js`, 64 ca, kiểm cả REST và Socket.IO |

- **File test unit mới phải được thêm vào script `test:unit` trong `package.json`** (danh sách file được liệt kê cứng).
- E2E **chỉ chạy trên database thử** (ví dụ `sos_care_test`), vì test tạo tài khoản, người thân và cảnh báo thật. Chạy server riêng ở cổng 8090 với `AI_BASE_URL` trỏ vào "AI giả" mà file test tự mở ở cổng 8099, nên test chat không tốn lượt gọi AI thật và câu trả lời luôn giống nhau. Các bước chuẩn bị nằm ở đầu file `tests/e2e.js`.
- Test dùng các hàm tách riêng được (không cần DB hoặc mạng): `googleToken` nhận `fetchImpl` giả, `facilityService` dùng dữ liệu mẫu `fixtures/overpassSample.json`, phần tính ngày của `health` là hàm thuần.

## 13. Những quyết định thiết kế đáng nhớ

1. **Controller mỏng, rule ở nơi riêng**: Joi ở `*Validation.js`, ngưỡng sức khoẻ ở một file, system prompt ở một chỗ.
2. **Không tin client**: bỏ field lạ, ép `role`, kiểm `:id`, lọc theo `userId`, dùng 404 thay 403.
3. **Không lộ thông tin**: cùng thông báo cho mọi lỗi đăng nhập và refresh, dùng hash giả để cân thời gian, không trả `password_hash`, không ghi query string vào log, lỗi 500 ở production chỉ trả thông báo chung.
4. **Chịu lỗi từng phần**: thiếu key AI thì chỉ `/api/chat` lỗi; Google chưa cấu hình thì chỉ đăng nhập Google lỗi; MQTT trống URL thì bỏ cầu nối; dọn token lỗi thì vẫn khởi động.
5. **Thống nhất định dạng**: mọi phản hồi dạng `{success, data, message, errors}` vì app Flutter đọc đúng dạng này, **không được đổi** nếu không sửa app.
6. **Tương thích ngược với app cũ**: nhận `history` và URL avatar tuyệt đối, nhận cả `deviceElderlyId` lẫn `wearableDevice`.
7. **Transaction ở chỗ cần nguyên tử**: tạo hoặc sửa người thân (kèm ghép thiết bị), lưu cặp tin nhắn chat.

## 14. Hạn chế đã biết

Nên nắm rõ để nói đúng khi trình bày, và để biết việc nào còn dang dở.

| Hạn chế | Chi tiết |
|---------|----------|
| `DEVICE_TOKEN` chỉ đặt trên server | Server thật đã đặt token nên REST của thiết bị cần `X-Device-Token`. Máy dev vẫn để trống: ai biết địa chỉ cũng gọi được `/api/sos`... nên đừng mở máy dev ra Internet. Nếu firmware sau này dùng REST thì phải gửi header |
| HTTPS chỉ có trên server | Server dùng Caddy tự cấp HTTPS. Backend vẫn là HTTP thuần phía sau Caddy; bản dev (`localhost`, IP LAN) không có HTTPS và Android bật `usesCleartextTraffic` |
| Chưa giới hạn số lần đăng nhập sai | Chưa có rate limit cho `/api/auth/login` |
| Broker công cộng | Server thật dùng Mosquitto riêng (TLS, có mật khẩu). Chỉ khi `DEVICE_MQTT_URL` trỏ broker công cộng (demo) thì tin SOS đi qua mạng chung, chưa mã hoá |
| Topic lệnh còi dùng chung | `esp32/sos/lenh` không phân theo thiết bị, lệnh `ON`/`OFF` tới mọi hộp đang nghe. Chưa có `deviceCode` trong topic |
| MQTT chỉ xử lý SOS và vị trí | Té ngã và nhịp tim chỉ đi qua REST (`/api/events`, `/api/device/status`). Hộp SOS thật hiện **không phát hiện té ngã**, đừng nói quá khi trình bày |
| Cache bệnh viện trong bộ nhớ | Mất khi khởi động lại, không chia sẻ giữa nhiều tiến trình |
| API sức khoẻ chưa được app dùng | Có sẵn và có test, giao diện chưa nối |
| Cảnh báo ra khỏi vùng an toàn (`geofence`) | Loại `geofence` có trong dữ liệu nhưng backend chưa tự sinh cảnh báo này, chỉ tạo thủ công được |
| Chưa sao lưu | Chưa có `pg_dump` định kỳ, chưa sao lưu khoá SSH `.pem` |
