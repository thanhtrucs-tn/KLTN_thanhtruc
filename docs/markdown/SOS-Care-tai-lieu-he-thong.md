# SOS Care — Tài liệu tổng quan hệ thống

> Hệ thống giúp người thân theo dõi người cao tuổi từ xa và nhận cảnh báo SOS. Khẩu hiệu: **Connected by Care.**
> Tài liệu tổng hợp từ mã nguồn và file cấu hình trong repo (commit `42a2a3b`, cập nhật 26/12/2026).
> Mục đánh dấu **[cần xác nhận]** là phần chưa kiểm chứng được trên thiết bị hoặc môi trường thật.

## Mục lục
1. Bài toán và phạm vi
2. Người dùng và chức năng
3. Kiến trúc tổng thể
4. Công nghệ sử dụng
5. Thiết kế backend
6. Cơ sở dữ liệu
7. Các luồng nghiệp vụ chính
8. Bảo mật
9. Hạ tầng triển khai
10. CI/CD
11. Kiểm thử
12. Vận hành và xử lý sự cố
13. Hạn chế và hướng phát triển
14. Thuật ngữ

---

## 1. Bài toán và phạm vi

Người cao tuổi ở nhà một mình có thể té ngã hoặc cần cấp cứu mà người thân không hay biết, cũng khó mô tả mình đang ở đâu. SOS Care gom các việc này vào một hệ thống:

- Người đeo bấm nút trên hộp SOS (ESP32) để gọi giúp.
- Người chăm sóc nhận cảnh báo ngay trên app, xem vị trí, chỉ đường và tìm cơ sở y tế gần đó.
- Người chăm sóc quản lý nhiều người thân, danh bạ khẩn cấp, thiết bị, và hỏi trợ lý AI.

**Ngoài phạm vi hiện tại:** repo chưa có firmware cho ESP32 (sketch nằm ngoài repo). Hệ thống đã chạy công khai trên AWS, xem mục 9.

### Số liệu dự án

| Hạng mục | Số lượng |
|---|---|
| Mã app Flutter (`frontend/lib`) | 136 file Dart, khoảng 24.600 dòng |
| Mã backend (`backend/src`) | 55 file JavaScript, khoảng 3.760 dòng |
| Mã kiểm thử | 21 file |
| Màn hình trong app (file `*_screen.dart`) | 26 |
| Nhóm chức năng trong app (`features/`) | 11 |
| Module backend | 7 |
| API REST | 32 endpoint |
| Bảng dữ liệu | 10 (11 file migration) |
| Test tự động chạy không cần server | 128 (56 backend, 72 app) |
| Lịch sử Git | 45 commit, từ 02/06/2026 đến 26/12/2026 |

## 2. Người dùng và chức năng

| Đối tượng | Vai trò |
|---|---|
| **Người chăm sóc** | Người duy nhất có tài khoản và dùng app (role `caregiver`) |
| **Người thân được theo dõi** | Không dùng app; đeo hoặc đặt hộp SOS cạnh mình |
| **Thiết bị** | Gửi SOS, vị trí, trạng thái; nhận lệnh bật/tắt còi |

App có 5 tab: **Trang chủ, Bản đồ, Sức khỏe, Lịch sử, Cài đặt**. Giao diện có tiếng Việt, tiếng Anh, chế độ sáng và tối.

### Mức độ hoàn thiện của từng chức năng

| Chức năng | Trạng thái |
|---|---|
| Đăng ký, đăng nhập, ghi nhớ đăng nhập | Chạy thật |
| Đăng nhập Google | Chạy thật trên web (đã cấu hình OAuth cho `thanhtruc10.id.vn`). Trên Android cần thêm OAuth client Android + SHA-1 **[cần xác nhận]** |
| Quản lý người thân, ảnh, danh bạ khẩn cấp, vị trí nhà | Chạy thật |
| Nhận cảnh báo SOS, té ngã realtime và thông báo trên máy | Chạy thật, **chỉ khi app đang chạy** |
| Lịch sử cảnh báo, đánh dấu đã đọc và đã xử lý | Chạy thật |
| Bản đồ vệ tinh, chỉ đường, tìm cơ sở y tế gần đó | Chạy thật |
| Trợ lý AI và lịch sử trò chuyện | Chạy thật (cần API key) |
| Ghép thiết bị bằng mã gõ tay hoặc quét QR | Chạy thật; quét bằng camera điện thoại **[cần xác nhận]** |
| Nhận SOS qua MQTT, bật/tắt còi từ xa | Chạy thật với hộp `SOS_BOX_01` qua Mosquitto TLS trên server; SOS từ hộp thật đã hiện lên web |
| Tour hướng dẫn lần đầu, Sổ tay hướng dẫn, nút AI nổi | Chạy thật |
| Số bước chân ở tab Sức khỏe | **Mô phỏng** (`step_simulator.dart`) |
| Cập nhật firmware thiết bị | **Mô phỏng**, backend chưa có API |
| Đổ chuông thiết bị, nghe xung quanh | **Mô phỏng giao diện**, chưa gửi lệnh tới thiết bị |
| Công tắc "tự động gọi" và "âm thanh cảnh báo" trong Cài đặt | Chỉ lưu lựa chọn, **chưa có xử lý phía sau** |
| Cảnh báo ra khỏi vùng an toàn | **Không có**. Còn trường dữ liệu và đoạn mã nghe sự kiện, nhưng backend không phát |

## 3. Kiến trúc tổng thể

```
 Hộp SOS ESP32                                Người chăm sóc
   │        │                                  (điện thoại / web)
   │ MQTT   │ HTTP (REST,                              ▲   │
   │ (TLS)  │ cần X-Device-Token)    Socket.IO (đẩy    │   │ REST + JWT (HTTPS)
   ▼        ▼                        cảnh báo realtime)│   ▼
 (REST và Socket.IO đi qua Cloudflare; MQTT nối thẳng tới server)
 ┌───────────────── Server AWS EC2 (Docker Compose) ───────────────┐
 │ caddy (80/443, HTTPS) ──► backend (Node.js, 8081) ──► PostgreSQL 16 │
 │ mosquitto (8883 TLS công khai, 1883 chỉ trong mạng Docker)       │
 └──────────┬────────────────────────────────────────────────────┘
            ▼ Dịch vụ bên ngoài
   Groq (AI) · Google (xác thực đăng nhập) · Overpass, Nominatim (cơ sở y tế)

 App gọi trực tiếp: Esri / MapTiler (bản đồ) · Nominatim, Photon (địa chỉ) · Google Maps (chỉ đường)
```

Hộp SOS thật nối thẳng vào Mosquitto của dự án (`mqtt.thanhtruc10.id.vn:8883`, TLS, có mật khẩu). Backend nối cùng broker qua mạng Docker (`DEVICE_MQTT_URL`). Ở máy dev, cùng cấu hình chạy với Mosquitto cục bộ.

**Kiểu kiến trúc: monolith phân module** (một backend, chia thư mục theo nghiệp vụ).

- *Vì sao:* quy mô một khoá luận, một người phát triển. Một khối dễ chạy, dễ gỡ lỗi và giữ được giao dịch (transaction) trong một database.
- *Đánh đổi:* không mở rộng riêng từng phần; backend dừng thì mất cả cảnh báo.

## 4. Công nghệ sử dụng

### 4.1 Ứng dụng và backend

| Công nghệ | Là gì | Làm gì trong hệ thống |
|---|---|---|
| **Flutter / Dart** | Bộ công cụ viết giao diện một lần, chạy nhiều nền tảng | Toàn bộ app (Android, web) |
| **http** | Thư viện gọi HTTP | `ApiClient` gắn token, tự làm mới phiên khi gặp 401 |
| **socket_io_client** | Kết nối hai chiều lâu dài | Nhận cảnh báo, vị trí, trạng thái ngay lập tức |
| **flutter_local_notifications** | Thông báo do chính app phát | Báo SOS, té ngã, pin yếu |
| **flutter_secure_storage** | Kho mã hóa của hệ điều hành | Lưu token đăng nhập |
| **flutter_map** | Thư viện bản đồ mã nguồn mở | Hiện vị trí, không cần key Google Maps |
| **mobile_scanner** | Quét mã | Quét QR ghép thiết bị |
| **Node.js (≥20)** | Môi trường chạy JavaScript phía server | Chạy backend |
| **Express 4** | Web framework | Định tuyến API, middleware |
| **Sequelize 6** | ORM: thao tác database bằng đối tượng | Model, quan hệ, migration, transaction |
| **PostgreSQL 16** | Cơ sở dữ liệu quan hệ | Lưu toàn bộ dữ liệu |
| **Socket.IO 4** | Thư viện realtime | Đẩy sự kiện vào đúng phòng của từng tài khoản |
| **mqtt** | Thư viện MQTT cho Node.js | Cầu nối với hộp SOS |
| **Joi** | Kiểm tra dữ liệu đầu vào | Chặn dữ liệu sai trước khi xử lý |
| **JWT** | Token có chữ ký | Xác định người dùng |
| **bcryptjs** | Băm mật khẩu có salt | Không lưu mật khẩu chữ thuần |
| **Multer** | Nhận file tải lên | Ảnh đại diện, tối đa 5MB |
| **Helmet, CORS, morgan** | Middleware bảo mật và ghi log | Header an toàn, giới hạn nguồn gọi, log request |

### 4.2 MQTT làm gì?

**MQTT** là giao thức nhắn tin rất nhẹ cho thiết bị IoT. Thiết bị không gọi thẳng server mà gửi tin vào một **topic** trên **broker**; ai đăng ký topic đó thì nhận được.

| Topic | Ai gửi | Nội dung |
|---|---|---|
| `esp32/sos/canhbao` | Hộp SOS | Tín hiệu SOS, tọa độ nếu GPS đã bắt được |
| `esp32/sos/vitri` | Hộp SOS, mỗi 5 giây | Tín hiệu còn sống, vị trí, phần trăm pin (nếu đo được) |
| `esp32/sos/lenh` | Backend | `ON` bật còi, `OFF` tắt còi |

Quy tắc xử lý (`mqttBridge.js`):

- Tin sai định dạng hoặc tin *retained* (tin cũ broker giữ lại) bị bỏ qua.
- `gps_fix: false` thì không lưu tọa độ.
- SOS lặp trong 30 giây khi cảnh báo trước chưa xử lý thì không tạo thêm.
- Im lặng quá 30 giây thì coi thiết bị mất kết nối.
- Trạng thái kết nối chỉ ghi database khi có thay đổi.

*Vì sao dùng MQTT:* hợp với vi điều khiển, tốn ít băng thông, và backend gửi lệnh ngược về thiết bị được mà thiết bị không cần mở cổng.

### 4.3 Docker làm gì?

**Docker** đóng gói ứng dụng cùng mọi thứ nó cần để chạy giống nhau trên mọi máy.

| Khái niệm | Ví dụ ở đây |
|---|---|
| Dockerfile (công thức tạo image) | `backend/Dockerfile` (nền `node:22-alpine`, chạy bằng user `node`, không phải root) |
| Docker Compose (khai báo nhiều container) | `backend/docker-compose.yml` |
| Container | `sos-care-api`, `sos-care-db`, `sos-care-mqtt` |
| Volume (dữ liệu bền) | `sos-care-postgres-data` |

Xóa hay tạo lại container **không mất dữ liệu**, trừ khi chạy `npm run docker:reset`.

### 4.4 Dịch vụ bên ngoài

| Dịch vụ | Dùng cho | Khi chưa cấu hình / lỗi |
|---|---|---|
| **Groq** (hoặc API tương thích OpenAI) | Trợ lý AI | Thiếu key trả 503; quá 12 giây trả 504 |
| **Google tokeninfo** | Xác thực đăng nhập Google | Thiếu `GOOGLE_CLIENT_ID` trả 503 |
| **Overpass (OpenStreetMap)**, dự phòng **Nominatim** | Tìm bệnh viện, phòng khám | Thử 3 máy chủ Overpass (tối đa 8 giây), hỏng hết thì dùng Nominatim; hỏng cả hai trả 503; kết quả thành công được nhớ 24 giờ |
| **MapTiler / Esri** | Ảnh vệ tinh | Không có key MapTiler thì dùng Esri (chỉ nên dùng khi demo) |
| **Nominatim, Photon** | Đổi tọa độ thành địa chỉ, tìm địa chỉ | Dịch vụ miễn phí, có giới hạn lượt gọi |
| **HiveMQ công cộng** | Broker MQTT chỉ khi demo | Không có bảo mật; bản chạy thật không dùng |

Đổi nhà cung cấp AI (Groq, OpenAI, OpenRouter, Ollama) chỉ cần đổi 3 biến `AI_*`, không sửa code.

## 5. Thiết kế backend

```
Request → Helmet/CORS/JSON → Router → Middleware (xác thực, kiểm tra dữ liệu) → Controller/Service → Sequelize → PostgreSQL
                                                                                    └─ lỗi → errorMiddleware
```

| Module (`backend/src/modules/`) | Trách nhiệm | Endpoint |
|---|---|---|
| auth | Đăng ký, đăng nhập, Google, làm mới phiên, hồ sơ, ảnh đại diện | 8 |
| relative | Người thân, danh bạ khẩn cấp, ghép thiết bị, còi từ xa | 7 |
| health | Thống kê nhịp tim, SpO2, nhiệt độ theo kỳ (**app hiện chưa gọi**) | 1 |
| alert | Lịch sử cảnh báo, đã đọc, đã xử lý | 5 |
| facility | Cơ sở y tế quanh một tọa độ | 1 |
| chat | Trợ lý AI và lịch sử trò chuyện | 4 |
| device | Nhận dữ liệu thiết bị (REST) và cầu nối MQTT | 5 |

Cộng thêm `GET /health`, tổng 32 endpoint.

Định dạng phản hồi thống nhất:

```json
{ "success": true, "data": {}, "message": "...", "errors": null }
```

Sự kiện realtime gửi vào phòng `user:<id>`: `sos:alert`, `event:fall`, `event:heart_rate`, `device:location`, `device:status`.

## 6. Cơ sở dữ liệu

| Nhóm | Bảng |
|---|---|
| Tài khoản | `users`, `refresh_tokens` |
| Người được theo dõi | `relatives`, `emergency_contacts` |
| Thiết bị | `devices`, `locations`, `device_statuses` |
| Cảnh báo | `alerts` |
| Trợ lý AI | `chat_conversations`, `chat_messages` |

Quan hệ chính:

```
users     1──n relatives 1──n emergency_contacts
relatives 1──0..1 devices 1──n locations
                  devices 1──n device_statuses
users     1──n alerts n──0..1 relatives, devices
users     1──n chat_conversations 1──n chat_messages
users     1──n refresh_tokens
```

Quy tắc khi xóa:

- Xóa người thân: xóa luôn liên hệ và cảnh báo của người đó; thiết bị trở về trạng thái chưa ghép.
- Xóa thiết bị: cảnh báo cũ vẫn được giữ.

**Quản lý thay đổi cấu trúc:** mỗi thay đổi là một file mới trong `backend/migrations/`, tự chạy mỗi khi container backend khởi động. Không sửa file migration cũ.

## 7. Các luồng nghiệp vụ chính

**Cảnh báo SOS:**

```
Bấm nút → MQTT hoặc POST /api/sos → tìm thiết bị theo mã → tìm người thân và tài khoản
   → lưu alerts → Socket.IO "sos:alert" → app hiện thông báo và mở màn khẩn cấp (ở bất kỳ tab nào)
   → người chăm sóc bấm "Xác nhận đã nhận cảnh báo" → PATCH /api/alerts/:id/acknowledge → backend gửi lệnh tắt còi
```

Thiết bị chưa ghép với ai thì không tạo cảnh báo.

**Trạng thái cảnh báo:** chưa đọc → đã đọc → đã xử lý. Xác nhận xử lý cũng tính là đã đọc.

**Mức độ cảnh báo:**

| Loại | Mức |
|---|---|
| SOS, té ngã | Khẩn cấp (`critical`) |
| Nhịp tim, SpO2 bất thường | Cần lưu ý (`warning`) |

**Ghép thiết bị:** nhập mã hoặc quét QR (nội dung QR chính là mã thiết bị). Mỗi người thân ghép tối đa một thiết bị; thiết bị đã ghép người khác thì bị từ chối (409). Tạo người thân và ghép thiết bị nằm trong một **transaction**.

**Còi từ xa:** `POST /api/relatives/:id/siren`. Thiết bị mất kết nối thì lệnh bật bị từ chối.

**Pin yếu:** app báo khi pin từ 20% trở xuống.

**Tìm cơ sở y tế:** trả tối đa 20 nơi, gần nhất trước, đã bỏ nha khoa, tiệm kính, thẩm mỹ, spa. SOS không có GPS thì app tìm quanh vị trí cuối cùng đã biết, không có nữa thì quanh nhà, và ghi rõ khoảng cách tính từ đâu. Khoảng cách tính theo đường chim bay, thời gian ước tính với vận tốc 25 km/h.

**Trợ lý AI:** câu hỏi + tối đa 10 tin nhắn gần nhất → gọi AI → lưu lịch sử. Câu trả lời bị cắt ngang thì hỏi lại một lần. AI **không đọc dữ liệu người thân**, chỉ trả lời kiến thức chung, không chẩn đoán, không kê đơn.

## 8. Bảo mật

| Biện pháp | Chi tiết |
|---|---|
| Mật khẩu | Băm bcrypt 10 vòng; sai email hay sai mật khẩu đều báo cùng một câu |
| Access token | JWT, mặc định sống 30 phút |
| Refresh token | Dùng một lần rồi đổi mới; database chỉ lưu bản băm SHA-256; token cũ bị dùng lại thì thu hồi cả chuỗi phiên |
| Ghi nhớ đăng nhập | Có: 30 ngày, lưu trong kho mã hóa. Không: phiên 1 ngày, token chỉ nằm trong RAM |
| Chống truy cập chéo | Mọi truy vấn người thân, cảnh báo, chat đều lọc theo tài khoản |
| Kiểm tra dữ liệu | Joi bỏ trường lạ, nên không thể tự gửi `role` khi đăng ký |
| Tải ảnh | Chỉ nhận định dạng ảnh, không nhận SVG, tối đa 5MB |
| Thiết bị (REST) | Header `X-Device-Token`, chỉ kiểm tra khi có đặt `DEVICE_TOKEN`. Server thật đã đặt, máy dev để trống |
| Mạng | PostgreSQL không mở ra ngoài (trên server chỉ trong mạng Docker); Mosquitto bắt buộc đăng nhập, phân quyền topic và dùng TLS ở cổng công khai 8883; web và API qua HTTPS (Caddy tự cấp chứng chỉ) |
| Bí mật | Nằm trong `.env.production`, không đưa lên Git; script đóng gói chặn file bí mật |

**Rủi ro còn lại, cần biết trước khi dùng thật:**

- Mọi thiết bị nghe chung một topic lệnh, nên một lệnh làm tất cả cùng kêu.
- Ở máy dev `DEVICE_TOKEN` để trống, nên ai biết mã thiết bị cũng gửi được cảnh báo qua REST. Đừng mở máy dev ra Internet.
- Tài khoản demo và dữ liệu mẫu trên server chưa có; chưa giới hạn tần suất chatbot trên link công khai.
- Ghép thiết bị không yêu cầu chứng minh sở hữu: biết mã là ghép được nếu chưa ai ghép.
- Chưa giới hạn số lần đăng nhập sai.
- Trên máy dev, app và backend nói chuyện bằng HTTP thường (Android đang bật `usesCleartextTraffic`). Server thật dùng HTTPS.
- Ảnh đại diện trong `/uploads` mở được nếu biết đường dẫn, không cần đăng nhập.

## 9. Hạ tầng triển khai

Có hai môi trường tách biệt, không chia sẻ dữ liệu:

| | Server (công khai) | Máy dev (laptop) |
|---|---|---|
| Địa chỉ | Web https://thanhtruc10.id.vn, API https://api.thanhtruc10.id.vn, MQTT `mqtt.thanhtruc10.id.vn:8883` | `http://localhost:8081` hoặc IP LAN |
| Máy | AWS EC2 `t3.micro`, Ubuntu 24.04, vùng Sydney, Elastic IP | Máy cá nhân |
| Compose | `docker-compose.yml` + `docker-compose.prod.yml` | `docker-compose.yml` |
| Mã chạy | Nằm trong image (sửa phải `--build`) | Gắn `./src`, nodemon tự chạy lại |
| DNS và proxy | Cloudflare (web và API đi qua proxy, `mqtt` trỏ thẳng về server) | Không |
| HTTPS | Có. Caddy trên server tự cấp chứng chỉ (Let's Encrypt), Cloudflare đứng phía trước | Không |
| Cơ sở dữ liệu | Riêng, không mở cổng ra ngoài | Riêng, mở `127.0.0.1:<DB_PORT>` |

Các service trên server:

| Service | Container | Cổng | Dữ liệu bền |
|---|---|---|---|
| postgres (`postgres:16-alpine`) | `sos-care-db` | chỉ trong mạng Docker | volume `sos-care-postgres-data` |
| mosquitto (`eclipse-mosquitto:2`) | `sos-care-mqtt` | 8883 (TLS, công khai); 1883 chỉ nội bộ | volume `sos-care-mosquitto-data` |
| backend (build từ `backend/Dockerfile`) | `sos-care-api` | 8081 (sau Caddy) | volume `sos-care-uploads` (ảnh) |
| caddy (`caddy:2-alpine`) | `sos-care-web` | 80, 443 | `./web` (bản web Flutter), volume `sos-care-caddy-data` |

- Postgres, mosquitto và backend có **healthcheck**; backend chỉ khởi động khi database sẵn sàng.
- Cloudflare có cache file tĩnh, nên sau khi đưa bản web mới lên phải xoá cache Cloudflare.
- Server không có git: mã được đưa lên bằng `scp`. Quy trình và lệnh kiểm tra: [TRIEN-KHAI-SERVER.md](TRIEN-KHAI-SERVER.md).
- Docker trên server không có IPv6, nên backend chạy với `NODE_OPTIONS=--dns-result-order=ipv4first --no-network-family-autoselection`.
- Điện thoại ở máy dev gọi backend qua IP LAN của máy tính, truyền bằng `--dart-define=API_URL=...`. Dùng server thật thì đặt `API_URL=https://api.thanhtruc10.id.vn`.

## 10. CI/CD

**Dự án chưa có CI/CD.** Quy trình hiện làm bằng tay:

```
Sửa code → flutter analyze, flutter test, npm run test:unit → commit
   → npm run docker:up (chạy thử ở máy dev)
   → đưa lên server: build web + scp, hoặc scp backend rồi docker compose up --build (xem TRIEN-KHAI-SERVER.md)
   → flutter build apk --release (app)
```

Đóng gói mã nguồn để nộp: `scripts/dong_goi.ps1` tạo file zip đã loại file bí mật, thư viện và file build.

APK bản release hiện **ký bằng khóa debug**, chưa phát hành lên store được.

Hướng bổ sung: GitHub Actions chạy ba lệnh kiểm tra ở trên mỗi khi push.

## 11. Kiểm thử

| Loại | Công cụ | Số lượng | Kết quả |
|---|---|---|---|
| Unit test backend | `node --test` | 56 | 56 đạt |
| Unit / widget test app | `flutter test` | 72 | 72 đạt |
| Phân tích tĩnh app | `flutter analyze` | — | Không có lỗi (26/12/2026) |
| End-to-end API và Socket.IO | `npm run test:e2e` | 64 ca trong `tests/e2e.js` | **Chưa chạy lại khi lập tài liệu** (cần database thử) |

- Backend kiểm thử: tìm cơ sở y tế, chat, thống kê sức khỏe, refresh token, đăng nhập Google, cầu nối MQTT.
- App kiểm thử: quy ước thiết kế (màu, icon), API người thân, làm mới phiên, đọc QR, tour hướng dẫn, Sổ tay, hộp thoại còi từ xa, tự mở cảnh báo SOS, cơ sở y tế gần nhất khi SOS không có GPS, giữ tab và kéo để làm mới, một số giao diện.
- Có trang giả lập hộp SOS tại `http://localhost:8081/simulator/` (chỉ máy dev, dùng Mosquitto cục bộ).

## 12. Vận hành và xử lý sự cố

| Hiện tượng | Kiểm tra |
|---|---|
| Backend không chạy | Docker Desktop đã mở chưa; `npm run docker:logs` |
| Thiếu biến môi trường | Server báo đúng tên biến; sửa `backend/.env.production` |
| Gọi REST của thiết bị trên server bị 401 | Gửi kèm header `X-Device-Token` (server đã đặt `DEVICE_TOKEN`) |
| Điện thoại không gọi được backend | Cùng Wi-Fi, đúng IP, mở cổng 8081 trong Windows Firewall |
| Không nhận được cảnh báo | Mã thiết bị trong app trùng `device_id` chưa; app có đang chạy không |
| Hộp SOS không kết nối | `DEVICE_MQTT_URL`, tên topic; ESP32 chỉ dùng Wi-Fi 2.4 GHz |
| Container MQTT thoát ngay | Chạy `npm run mqtt:setup` |
| Web vẫn hiện bản cũ sau khi đưa bản mới lên | Xoá cache Cloudflare (Purge Everything), rồi Ctrl + F5 |
| Trợ lý AI báo lỗi | Kiểm tra `AI_API_KEY`, `AI_BASE_URL`, `AI_MODEL` |
| Nút Google báo chưa cấu hình | Xem `CAU-HINH.md` mục 3 |

**Cần sao lưu:** database (volume `sos-care-postgres-data`), ảnh (`backend/public/uploads` ở máy dev, volume `sos-care-uploads` trên server) và khoá SSH `.pem`.

> **Rủi ro:** repo **không có** service sao lưu, cũng chưa có giám sát và cảnh báo khi server dừng.

## 13. Hạn chế và hướng phát triển

| Hạn chế | Hướng cải thiện |
|---|---|
| App tắt thì không nhận được SOS | Thêm thông báo đẩy từ server (Firebase Cloud Messaging) |
| Repo chưa có firmware ESP32 | Đưa mã Arduino vào repo, ghi rõ linh kiện **[cần xác nhận linh kiện]** |
| Topic MQTT dùng chung cho mọi hộp (broker đã riêng, có mật khẩu và TLS) | Mỗi thiết bị một topic |
| Bảng `locations` tăng liên tục (có thể mỗi 5 giây một dòng) | Chỉ lưu khi di chuyển đủ xa, hoặc xóa dữ liệu cũ định kỳ |
| Chưa dữ liệu và tài khoản demo riêng trên server | Tạo tài khoản và dữ liệu mẫu trước buổi bảo vệ |
| Chưa sao lưu (`pg_dump`) và giám sát | Sao lưu database hằng đêm, dùng Uptime Kuma |
| Chưa CI | GitHub Actions |
| Chưa đổi và quên mật khẩu | Thêm API và màn hình |
| Chưa giới hạn đăng nhập sai | Thêm rate limit |
| Nhiều chức năng còn mô phỏng (mục 2) | Làm thật số bước, đổ chuông, nghe xung quanh, cập nhật firmware |
| Chưa cảnh báo vùng an toàn | Tính khoảng cách tới vị trí nhà khi nhận tọa độ |
| `applicationId` còn là `com.dev.kltn_thanhtruc`, ký bằng khóa debug | Đổi ID, tạo khóa ký riêng trước khi phát hành |

## 14. Thuật ngữ

| Thuật ngữ | Giải thích |
|---|---|
| API | Giao diện để ứng dụng gọi chức năng của server |
| REST | Kiểu API dùng HTTP: gửi yêu cầu, nhận phản hồi |
| Realtime / Socket.IO | Server chủ động đẩy dữ liệu tới app |
| MQTT / Broker / Topic | Giao thức IoT / máy trung chuyển tin / "kênh" của tin |
| IoT | Thiết bị vật lý có kết nối mạng |
| ESP32 | Vi điều khiển giá rẻ có Wi-Fi |
| ORM | Ánh xạ bảng database thành đối tượng trong code |
| Migration | File tạo hoặc đổi cấu trúc bảng |
| Transaction | Nhóm thao tác cùng thành công hoặc cùng hủy |
| JWT / Refresh token | Thẻ đăng nhập ngắn hạn / thẻ để xin thẻ mới |
| Middleware | Bước kiểm tra chạy trước khi xử lý yêu cầu |
| Container / Image | Bản đang chạy / bản đóng gói |
| Healthcheck | Kiểm tra tự động dịch vụ còn hoạt động |
| CI/CD | Tự động kiểm tra và triển khai |
| Push notification | Thông báo do server gửi tới máy, kể cả khi app đã đóng |
