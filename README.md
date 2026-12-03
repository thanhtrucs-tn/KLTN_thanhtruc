# SOS Care

Ứng dụng giúp người thân theo dõi người cao tuổi từ xa: nhận cảnh báo SOS và té ngã ngay lập tức, xem vị trí trên bản đồ, quản lý thiết bị đeo và hỏi trợ lý AI về cách chăm sóc.

> Khẩu hiệu: **Connected by Care.**

## Đọc tài liệu theo thứ tự

| Tài liệu | Dành cho việc gì |
|---|---|
| README.md (file này) | Hiểu dự án, cài đặt và chạy được |
| [docs/markdown/KIEN-TRUC.md](docs/markdown/KIEN-TRUC.md) | Hiểu code: luồng dữ liệu, màn nào ở file nào, từ điển thuật ngữ |
| [docs/markdown/CAU-HINH.md](docs/markdown/CAU-HINH.md) | Biến môi trường, đăng nhập Google, mã QR, bản đồ, trợ lý AI |
| [docs/markdown/KET-NOI-THIET-BI.md](docs/markdown/KET-NOI-THIET-BI.md) | Nối thiết bị thật (ESP32) với hệ thống |
| [backend/README.md](backend/README.md) | Lệnh, API và cấu trúc của backend |

## Hệ thống gồm những gì

```text
Thiết bị đeo / hộp SOS  ──REST──►  Backend (Node.js)  ──Socket.IO──►  App Flutter (người chăm sóc)
                                        │      ▲                              │
                                        ▼      └──────────── REST + JWT ──────┘
                                    PostgreSQL
```

| Thư mục | Nội dung | Công nghệ |
|---|---|---|
| `frontend/` | Ứng dụng cho người chăm sóc (Android, web) | Flutter, Dart |
| `backend/` | API, realtime, cơ sở dữ liệu, broker MQTT | Node.js, Express, PostgreSQL, Sequelize, Socket.IO, Docker |
| `scripts/` | Script đóng gói mã nguồn | PowerShell |
| `docs/markdown/` | Tài liệu bàn giao | |

## Tính năng

Năm tab chính của app: **Trang chủ, Bản đồ, Sức khỏe, Lịch sử, Cài đặt**.

| Tính năng | Trạng thái |
|---|---|
| Đăng ký, đăng nhập, ghi nhớ đăng nhập, đăng nhập Google | Chạy thật |
| Quản lý nhiều người thân, ảnh, danh bạ khẩn cấp, vị trí nhà | Chạy thật |
| Nhận cảnh báo SOS / té ngã realtime, thông báo trên máy | Chạy thật |
| Lịch sử cảnh báo, đánh dấu đã đọc, đã xử lý | Chạy thật |
| Bản đồ vị trí, chỉ đường, tìm cơ sở y tế gần đó | Chạy thật |
| Trợ lý AI và lịch sử trò chuyện | Chạy thật (cần API key) |
| Ghép thiết bị bằng mã gõ tay hoặc quét QR | Chạy thật (chưa thử quét bằng camera trên máy thật) |
| Số bước chân ở tab Sức khỏe | **Mô phỏng** (`frontend/lib/features/health/utils/step_simulator.dart`) |
| Cập nhật firmware thiết bị | **Mô phỏng** (backend chưa có API) |
| Đổ chuông thiết bị, nghe môi trường xung quanh, gọi điện trong app | **Mô phỏng giao diện** (chưa gửi lệnh tới thiết bị) |
| Nhận SOS qua MQTT | **Chưa xong**: broker đã chạy, backend chưa nghe MQTT |

## Cài đặt lần đầu (Windows)

Cần có: [Docker Desktop](https://www.docker.com/products/docker-desktop/), [Node.js](https://nodejs.org/) bản 20 trở lên, [Flutter](https://docs.flutter.dev/get-started/install) bản 3.41 trở lên.

Mở PowerShell tại thư mục dự án rồi làm lần lượt.

**1. Tạo file cấu hình backend** từ file mẫu, sau đó mở `backend\.env.production` và điền `DB_PASSWORD`, `JWT_SECRET`, `MQTT_PASSWORD`, `MQTT_DEVICE_PASSWORD`:

```powershell
Copy-Item backend\.env.dev backend\.env.production
```

**2. Cài thư viện backend:**

```powershell
cd backend; npm install
```

**3. Tạo file mật khẩu cho broker MQTT** (Docker Desktop phải đang mở):

```powershell
npm run mqtt:setup
```

**4. Khởi động backend, cơ sở dữ liệu và broker:**

```powershell
npm run docker:up
```

Mở `http://localhost:8081/health`. Thấy `"success": true` là backend đã chạy.

**5. Cài thư viện app:**

```powershell
cd ..\frontend; flutter pub get
```

## Chạy hằng ngày

**1. Bật backend** (mở Docker Desktop trước):

```powershell
cd backend; npm run docker:up
```

**2. Chạy app trong VS Code.** Mở thư mục gốc của dự án (cần extension Flutter), vào mục Run and Debug, chọn một cấu hình rồi bấm **F5**:

| Cấu hình | Dùng khi |
|---|---|
| SOS Care: Điện thoại (cùng Wi-Fi) | Chạy trên điện thoại. VS Code hỏi IPv4 của laptop (xem bằng `ipconfig`); điện thoại và laptop cùng Wi-Fi |
| SOS Care: Chrome | Chạy trên web, cổng 5000 |

Cấu hình nằm ở `.vscode/launch.json`.

Chưa có tài khoản thì bấm **Đăng ký** trong app.

## Đóng gói APK

```powershell
cd frontend; flutter build apk --release --dart-define=API_URL=http://<IP_LAN>:8081
```

File nằm ở `frontend\build\app\outputs\flutter-apk\app-release.apk`.

## Kiểm thử

| Lệnh | Chạy trong | Kiểm tra gì |
|---|---|---|
| `flutter analyze` | `frontend` | Lỗi và cảnh báo trong code Dart |
| `flutter test` | `frontend` | Test giao diện, API client, quy ước thiết kế |
| `npm run test:unit` | `backend` | Test nghiệp vụ backend, không cần DB |
| `npm run test:e2e` | `backend` | Test đầu-cuối, **chỉ chạy trên DB thử** (xem `backend/README.md`) |

## Đóng gói mã nguồn để nộp hoặc bàn giao

Đừng nén cả thư mục bằng tay vì sẽ dính mật khẩu và API key. Dùng script, nó tạo file zip đã loại bỏ file bí mật, thư viện tải về và file build:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\dong_goi.ps1
```

## Lỗi thường gặp

| Hiện tượng | Cách xử lý |
|---|---|
| Không khởi động được backend | Mở Docker Desktop, đợi chạy xong rồi thử lại |
| Điện thoại không gọi được backend | Cùng Wi-Fi, đúng `IP_LAN`, cho phép cổng 8081 trong Windows Firewall |
| Container MQTT thoát ngay | Chưa chạy `npm run mqtt:setup` |
| Nút Google báo chưa cấu hình | Xem phần Google trong `docs/markdown/CAU-HINH.md` |
| Build Flutter lỗi trên Windows do đường dẫn có dấu cách | Xem ghi chú `dependency_overrides` trong `frontend/pubspec.yaml` |

## Việc nên làm tiếp

1. Viết cầu nối MQTT trong backend (mô tả trong `docs/markdown/KET-NOI-THIET-BI.md`).
2. Viết firmware ESP32 (repo chưa có mã Arduino).
3. Thay số bước chân mô phỏng bằng dữ liệu từ cảm biến.
4. Làm thật các lệnh đổ chuông, nghe xung quanh và cập nhật firmware.
5. Đổi `applicationId` (đang là `com.dev.kltn_thanhtruc`) và dùng HTTPS trước khi phát hành.
