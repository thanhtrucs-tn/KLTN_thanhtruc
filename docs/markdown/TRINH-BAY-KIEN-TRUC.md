# SOS Care — Kiến trúc hệ thống (bản để hiểu và trình bày)

Tài liệu này dùng để đọc trước khi bảo vệ. Chi tiết đầy đủ hơn nằm ở [SOS-Care-tai-lieu-he-thong.md](SOS-Care-tai-lieu-he-thong.md).

**Cách đọc:** mục 1–3 để nắm bức tranh, mục 4–7 để hiểu sâu, mục 8–10 để trình bày và trả lời câu hỏi.

---

## 1. Giới thiệu trong 30 giây

> "SOS Care giúp người thân theo dõi người cao tuổi từ xa. Người già bấm nút trên hộp SOS, điện thoại của người chăm sóc nhận cảnh báo ngay, xem được vị trí, chỉ đường và tìm cơ sở y tế gần đó. Hệ thống gồm thiết bị ESP32, backend Node.js với PostgreSQL, và ứng dụng Flutter."

Có **ba nhóm người/vật** tham gia:

| Ai | Làm gì |
|---|---|
| Người cao tuổi | Không dùng app, chỉ cần bấm nút trên hộp |
| Hộp SOS (ESP32) | Gửi SOS, vị trí; nhận lệnh bật/tắt còi |
| Người chăm sóc | Người duy nhất có tài khoản, dùng app |

## 2. Bức tranh toàn cảnh

```text
 ┌────────────┐   MQTT    ┌──────────────┐
 │ Hộp SOS    │ ────────► │ Broker MQTT  │
 │ (ESP32)    │ ◄──────── │ (Mosquitto,  │
 └────────────┘  lệnh còi │  TLS 8883)   │
                           └──────┬───────┘
                                 │
                                 ▼
                    ┌────────────────────────┐      ┌──────────────┐
                    │ BACKEND                │ ───► │ PostgreSQL   │
                    │ Node.js + Express      │ ◄─── │ 10 bảng      │
                    └──┬──────────────┬──────┘      └──────────────┘
          REST (app hỏi)│              │ Socket.IO (server đẩy)
                        ▼              ▼
                    ┌────────────────────────┐
                    │ APP FLUTTER            │
                    │ (người chăm sóc)       │
                    └────────────────────────┘
```

Ví dụ dễ nhớ, coi hệ thống như một **trực tổng đài**:

| Thành phần | Giống như | Việc làm |
|---|---|---|
| Hộp SOS | Chuông gọi ở giường | Báo có chuyện |
| Broker MQTT | Bưu cục trung chuyển | Nhận tin và chuyển cho ai đã đăng ký |
| Backend | Nhân viên trực | Kiểm tra, ghi sổ, gọi đúng người nhà |
| PostgreSQL | Sổ ghi chép | Lưu mọi thứ |
| App | Điện thoại người nhà | Nhận tin và xử lý |

### Ba kiểu nói chuyện (hội đồng rất hay hỏi)

| Giao thức | Giữa ai | Đặc điểm | Vì sao chọn |
|---|---|---|---|
| **MQTT** | Hộp SOS ↔ backend | Tin nhỏ, qua broker, theo "kênh" (topic) | Nhẹ, hợp vi điều khiển; backend gửi lệnh ngược về được |
| **REST** (HTTP) | App → backend | Hỏi thì mới trả lời | Hợp cho đăng nhập, thêm/sửa/xóa dữ liệu |
| **Socket.IO** | Backend → app | Giữ kết nối, server chủ động đẩy | Cảnh báo tới ngay, app không phải hỏi liên tục |

Backend cũng nhận dữ liệu thiết bị qua REST (`POST /api/sos`, ...), dùng cho thiết bị không có MQTT hoặc để giả lập khi test.

## 3. Công nghệ và lý do chọn

| Phần | Công nghệ | Lý do |
|---|---|---|
| App | Flutter (Dart) | Viết một lần, chạy Android và web |
| Backend | Node.js 20+, Express 4 | Xử lý tốt nhiều kết nối chờ (I/O), hợp với realtime |
| Database | PostgreSQL 16 | Dữ liệu có quan hệ rõ ràng, cần khóa ngoại và transaction |
| ORM | Sequelize 6 | Thao tác database bằng đối tượng, có migration |
| Realtime | Socket.IO 4 | Có sẵn "phòng" và tự nối lại |
| IoT | MQTT | Chuẩn phổ biến cho thiết bị |
| Đóng gói | Docker Compose | Một lệnh chạy đủ database, broker, backend |
| Chạy thật | AWS EC2 + Caddy, Cloudflare đứng trước web và API | Web và API có HTTPS, MQTT qua TLS (nối thẳng tới EC2), địa chỉ https://thanhtruc10.id.vn |
| Bản đồ | flutter_map, ảnh vệ tinh Esri hoặc MapTiler; dữ liệu cơ sở y tế và địa chỉ từ OpenStreetMap | Không cần key Google Maps |
| AI | API chuẩn OpenAI (đang dùng Groq) | Đổi nhà cung cấp chỉ cần sửa cấu hình |

## 4. Kiến trúc backend

**Kiểu: monolith phân module.** Một chương trình duy nhất, nhưng code chia theo nghiệp vụ.

- *Vì sao không dùng microservices:* một người làm, quy mô khóa luận. Một khối dễ chạy, dễ gỡ lỗi, giữ được transaction.
- *Đánh đổi:* không mở rộng riêng từng phần; backend dừng thì mất cả cảnh báo.

Một request đi qua các lớp:

```text
Request → Middleware chung → Route → Xác thực → Kiểm tra dữ liệu → Controller → Model → PostgreSQL
          (helmet, CORS)             (JWT)       (Joi)              (xử lý)     (Sequelize)
                                        Lỗi ở bất kỳ đâu → errorMiddleware → trả JSON thống nhất
```

Mọi phản hồi cùng một khuôn:

```json
{ "success": true, "data": {}, "message": "...", "errors": null }
```

**7 module** trong `backend/src/modules/`:

| Module | Việc làm |
|---|---|
| `auth` | Đăng ký, đăng nhập, Google, làm mới phiên, hồ sơ |
| `relative` | Người thân, danh bạ khẩn cấp, ghép thiết bị, còi từ xa |
| `device` | Nhận dữ liệu thiết bị qua REST và MQTT |
| `alert` | Lịch sử cảnh báo, đã đọc, đã xử lý |
| `facility` | Tìm cơ sở y tế quanh một tọa độ |
| `chat` | Trợ lý AI và lịch sử trò chuyện |
| `health` | Thống kê số đo sức khỏe (app hiện chưa gọi) |

Tổng cộng **32 API**.

## 5. Kiến trúc app Flutter

App chia theo **lớp**, mỗi lớp một việc:

```text
 features/   Màn hình từng chức năng        (cái người dùng thấy)
     │  dùng
     ▼
 core/       State toàn cục, model, chữ     (dữ liệu app đang giữ)
     ▲  cập nhật
     │
 services/   Gọi API, socket, thông báo     (nói chuyện với bên ngoài)
```

Ngoài ra có `app/` (khung 5 tab, cổng đăng nhập), `theme/` (màu, icon, kiểu chữ) và `ui/` (mảnh giao diện dùng chung).

**Quản lý state:** `AppState` là một đối tượng duy nhất (`ChangeNotifier`). Dữ liệu đổi thì nó gọi `notifyListeners()`, màn hình đang nghe tự vẽ lại.

## 6. Cơ sở dữ liệu (10 bảng)

```text
users ──┬──< relatives ──┬──< emergency_contacts
        │                └──── devices (tối đa 1) ──┬──< locations
        │                                           └──< device_statuses
        ├──< alerts  >── (có thể gắn với relative và device)
        ├──< chat_conversations ──< chat_messages
        └──< refresh_tokens

 A ──< B  nghĩa là: một A có nhiều B
```

- Một tài khoản theo dõi nhiều người thân, mỗi người thân ghép **tối đa một** thiết bị.
- Cấu trúc bảng thay đổi bằng **migration** (file mới, không sửa file cũ), tự chạy khi container backend khởi động.

## 7. Ba luồng quan trọng nhất

### 7.1 Bấm nút SOS (luồng chính, học thuộc)

```text
1. Người già bấm nút
2. ESP32 gửi tin lên topic esp32/sos/canhbao
3. Backend (mqttBridge.js) nhận, kiểm tra định dạng
4. Tìm thiết bị theo mã → người thân → tài khoản chăm sóc
5. Lưu một dòng vào bảng alerts
6. Socket.IO gửi "sos:alert" vào phòng user:<id>
7. App hiện thông báo và mở màn khẩn cấp, dù đang ở tab nào
8. Người chăm sóc bấm "Xác nhận đã nhận cảnh báo" → backend gửi OFF → hộp tắt còi
```

Các tình huống backend đã tính tới:

| Tình huống | Xử lý |
|---|---|
| Tin sai định dạng | Bỏ qua |
| Tin cũ broker giữ lại (retained) | Bỏ qua |
| Bấm liên tục trong 30 giây, cảnh báo trước chưa xử lý | Không tạo cảnh báo trùng |
| GPS chưa bắt được | Vẫn báo SOS, không lưu tọa độ sai |
| Thiết bị chưa ghép với ai | Không tạo cảnh báo |
| Im lặng quá 30 giây | Đánh dấu mất kết nối |

### 7.2 Đăng nhập và giữ phiên

```text
Đăng nhập ─► nhận 2 thẻ: access token (30 phút) + refresh token (30 ngày hoặc 1 ngày)
Gọi API   ─► kèm access token
Hết hạn   ─► app tự đổi refresh token lấy cặp mới, người dùng không phải đăng nhập lại
```

*Vì sao hai thẻ:* access token sống ngắn nên lộ cũng ít nguy hiểm; refresh token lưu trong database (bản băm) nên thu hồi được. Refresh token chỉ dùng một lần, nếu token cũ bị dùng lại thì thu hồi cả chuỗi phiên.

### 7.3 Trợ lý AI

```text
Câu hỏi + 10 tin nhắn gần nhất + lời dặn vai trò → backend gọi AI → lưu lịch sử → trả app
```

- API key nằm ở **backend**, app không giữ key.
- AI **không đọc dữ liệu người thân**, được dặn không chẩn đoán, không kê đơn.
- Câu trả lời bị cắt ngang thì hỏi lại một lần.

## 8. Bảo mật

**Đã làm:**

- Mật khẩu băm bằng bcrypt, không lưu chữ thuần.
- JWT có hạn ngắn, refresh token xoay vòng.
- Mỗi tài khoản chỉ đọc được dữ liệu của mình và chỉ nhận cảnh báo trong phòng của mình.
- Joi kiểm tra dữ liệu vào, Helmet thêm header an toàn.
- Server thật dùng HTTPS (Caddy), MQTT có TLS và mật khẩu, phân quyền topic theo thiết bị (`acl`).
- API REST của thiết bị cần `X-Device-Token` (đã đặt trên server).
- Bí mật nằm trong `.env.production`, không đưa lên Git.

**Chưa làm (nói thẳng nếu được hỏi):**

- Chưa giới hạn số lần đăng nhập sai, chưa giới hạn tần suất chatbot trên link công khai.
- Mọi hộp nghe chung một topic lệnh còi.
- Chưa sao lưu database định kỳ, chưa giám sát khi server dừng.
- Máy dev để trống `DEVICE_TOKEN` và dùng HTTP thường (chỉ dùng trong mạng nhà).

## 9. Kịch bản trình bày (khoảng 5 phút)

| Phần | Thời gian | Nói gì | Chiếu gì |
|---|---|---|---|
| Bài toán | 30 giây | Người già ở một mình, té ngã không ai hay, khó tả vị trí | Mục 1 |
| Kiến trúc tổng thể | 1 phút | Ba khối: thiết bị, backend, app; ba giao thức | Sơ đồ mục 2 |
| Luồng SOS | 1 phút 30 | Đi theo 8 bước | Mục 7.1 |
| Backend và database | 1 phút | Monolith phân module, 7 module, 10 bảng | Mục 4, 6 |
| Bảo mật và kiểm thử | 30 giây | Bcrypt, JWT, HTTPS, MQTT TLS; 128 test tự động | Mục 8 |
| Hạn chế, hướng phát triển | 30 giây | Push notification, topic MQTT riêng cho từng hộp, sao lưu và giám sát server, CI | Mục 8 (phần "Chưa làm") |

Sau đó demo.

### Cái gì thật, cái gì mô phỏng (nhớ kỹ, đừng nói quá)

| Thật | Mô phỏng hoặc chưa có |
|---|---|
| Đăng nhập, quản lý người thân và danh bạ | Số bước chân ở tab Sức khỏe: **mô phỏng** |
| Cảnh báo SOS realtime, lịch sử cảnh báo | Đổ chuông thiết bị, nghe xung quanh: **chỉ giao diện** |
| Vị trí trên bản đồ, tìm cơ sở y tế | Cập nhật firmware: **mô phỏng** |
| Còi từ xa (lệnh MQTT) | Cảnh báo vùng an toàn: **chưa có** |
| Trợ lý AI | Gọi tự động: **chưa có** |

Lưu ý về **té ngã, nhịp tim**: backend và app **nhận được** sự kiện này qua REST, nhưng cầu nối MQTT chỉ xử lý SOS và vị trí. Nếu hộp không có cảm biến thì nói "hệ thống sẵn sàng nhận", không nói "hộp phát hiện té ngã".

## 10. Câu hỏi hội đồng có thể hỏi

**Vì sao cần cả REST và Socket.IO?**
REST là app hỏi thì server mới trả lời. SOS cần server chủ động báo ngay, nên dùng Socket.IO.

**Vì sao hộp SOS dùng MQTT mà không gọi HTTP?**
MQTT nhẹ, giữ kết nối, và cho phép backend gửi lệnh bật còi về hộp dù hộp nằm sau router, không cần mở cổng.

**Sao biết gửi cảnh báo cho đúng người?**
Mã thiết bị → thiết bị → người thân → tài khoản. Socket.IO chỉ gửi vào phòng `user:<id>` của tài khoản đó, và phải có JWT hợp lệ mới vào được phòng.

**Tắt app thì có nhận được SOS không?**
Chưa. Thông báo hiện do app đang chạy phát ra. Cảnh báo vẫn được lưu trong database, mở app là xem được. Hướng cải thiện là Firebase Cloud Messaging.

**Mất mạng thì sao?**
Hộp mất mạng thì không gửi được SOS; sau 30 giây im lặng app hiện mất kết nối. App mất mạng thì Socket.IO tự thử nối lại.

**Sao không dùng Firebase cho nhanh?**
Muốn tự thiết kế API, database và phân quyền, đồng thời nối được thiết bị qua MQTT và chủ động nơi lưu dữ liệu.

**Docker để làm gì?**
Đóng gói backend, database, broker để máy nào cũng chạy giống nhau bằng một lệnh.

**Kiểm thử thế nào?**
128 test tự động đều đạt: 56 unit test backend (`node --test`) và 72 test app (`flutter test`). Ngoài ra có kịch bản end-to-end và trang giả lập hộp SOS.

**Nhiều người dùng thì có chịu nổi không?**
Chưa đo tải. Khi lớn hơn có thể chạy nhiều backend (Socket.IO cần thêm Redis adapter) và dọn bảng `locations` vì nó tăng nhanh.

**Nếu làm tiếp sẽ làm gì?**
Push notification, mỗi thiết bị một topic MQTT, sao lưu database và giám sát server, giới hạn tần suất đăng nhập và chatbot, CI.

## 11. Checklist trước khi demo

**Cách 1: dùng server thật** (nên ưu tiên, không phụ thuộc laptop): mở https://thanhtruc10.id.vn, đăng nhập (server có cơ sở dữ liệu riêng, tài khoản ở máy dev không có sẵn), và kiểm tra https://api.thanhtruc10.id.vn/health thấy `status: ok`.

**Cách 2: chạy ở máy dev:**

1. Mở Docker Desktop, vào thư mục `backend`, chạy `npm run docker:up`.
2. Mở `http://localhost:8081/health`, thấy `status: ok`.
3. Nhấn F5 trong VS Code để chạy app, đăng nhập.

Sau đó, cho cả hai cách:

4. Kiểm tra người thân đã ghép đúng mã thiết bị (trùng `device_id` trên hộp).
5. Bật hộp SOS (Wi-Fi 2.4 GHz), đợi app hiện đang kết nối.
6. Bấm nút thử một lần **trước** giờ bảo vệ.

**Phương án dự phòng** nếu hộp hoặc mạng lỗi: gửi SOS bằng lệnh PowerShell ở [KET-NOI-THIET-BI.md](KET-NOI-THIET-BI.md), mục 2. Nếu gửi lên server thật thì phải thêm header `X-Device-Token`. Nên quay sẵn video demo.
