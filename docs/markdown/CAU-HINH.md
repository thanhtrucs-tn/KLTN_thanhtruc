# Cấu hình

## 1. Biến môi trường backend

Backend đọc `backend/.env.production`. Danh sách biến cần khai báo kèm giải thích nằm trong file mẫu [backend/.env.dev](../../backend/.env.dev) (file này có trên Git nên không được điền mật khẩu hay API key).

| Nhóm | Bắt buộc | Thiếu thì sao |
|---|---|---|
| `PORT`, `DB_*`, `JWT_SECRET` | Có | Server không khởi động và báo tên biến thiếu |
| `MQTT_*` (trừ các biến dưới) | Có khi chạy Docker | Broker Mosquitto không khởi động |
| `DEVICE_MQTT_URL`, `MQTT_TOPIC_*` | Không | Thiếu `DEVICE_MQTT_URL` thì backend không nhận tin từ ESP32 |
| `GOOGLE_CLIENT_ID` | Không | Đăng nhập Google tắt |
| `OVERPASS_URL`, `NOMINATIM_URL` | Không | Dùng 3 máy chủ Overpass và máy chủ Nominatim mặc định |
| `DEVICE_TOKEN` | Không | Không kiểm tra các API REST của thiết bị (server thật đã đặt, máy dev để trống) |
| `AI_*` | Không | Riêng trợ lý AI báo lỗi 503 |

`DEVICE_TOKEN` sinh bằng một chuỗi ngẫu nhiên dài, ví dụ lệnh `openssl rand -hex 24`. Server thật và máy dev dùng hai file `.env.production` **khác nhau**.

File chứa bí mật (`.env.production`, `backend/mosquitto/config/passwd`, `backend/mosquitto/prod/passwd`) **không được commit và không gửi kèm mã nguồn**. Người nhận bàn giao tự tạo giá trị mới.

## 2. Tham số lúc chạy app (`--dart-define`)

| Tên | Ý nghĩa | Mặc định |
|---|---|---|
| `API_URL` | Địa chỉ backend | `http://localhost:8081` |
| `GOOGLE_CLIENT_ID` | Web Client ID của Google | trống |
| `MAPTILER_KEY` | Key bản đồ vệ tinh MapTiler | trống, dùng ảnh vệ tinh Esri (chỉ nên dùng khi demo) |

## 3. Đăng nhập bằng Google

Quy tắc của app: Google **chỉ để đăng nhập**. Người dùng phải đăng ký bằng form trước, sau đó đăng nhập Google bằng đúng email đó.

1. Vào [Google Cloud Console](https://console.cloud.google.com/), tạo project.
2. Cấu hình màn hình đồng ý OAuth (OAuth consent screen / Google Auth Platform). Khi còn ở chế độ thử nghiệm thì thêm email vào danh sách người dùng thử.
3. Tạo OAuth Client loại **Ứng dụng web**. Thêm `http://localhost:5000` vào "Authorized JavaScript origins".
4. Muốn đăng nhập trên Android thì tạo thêm Client loại **Android**: package `com.dev.kltn_thanhtruc` và mã SHA-1 lấy bằng lệnh dưới.

```powershell
cd frontend\android; .\gradlew signingReport
```

5. Ghi **Web** Client ID (không phải Android) vào `backend\.env.production`:

```text
GOOGLE_CLIENT_ID=xxxxxxxx.apps.googleusercontent.com
```

6. Ghi cùng mã đó vào `--dart-define=GOOGLE_CLIENT_ID=...` ở cả hai cấu hình trong `.vscode/launch.json`, rồi khởi động lại backend và bấm F5. Chạy web phải dùng cổng 5000 (cấu hình Chrome đã đặt sẵn).

Không cần client secret.

## 4. Mã QR của thiết bị

Nội dung mã QR chỉ là **đúng mã thiết bị**, ví dụ `ELDERLY-001`: tối đa 30 ký tự, một dòng, không phải đường link. Tạo bằng bất kỳ trang tạo QR nào rồi in dán lên thiết bị. Quy tắc đọc nằm ở `frontend/lib/features/device/utils/device_qr.dart`.

Quét được trên Android, iOS và web (cần cho phép camera). Không quét được thì gõ tay.

## 5. Trợ lý AI

Backend gọi API chuẩn OpenAI-compatible (`{AI_BASE_URL}/chat/completions`).

| Nhà cung cấp | `AI_BASE_URL` | Ví dụ `AI_MODEL` |
|---|---|---|
| Groq | `https://api.groq.com/openai/v1` | `llama-3.3-70b-versatile` |
| OpenAI | `https://api.openai.com/v1` | `gpt-4o-mini` |
| Ollama (chạy trên máy) | `http://localhost:11434/v1` | `llama3.2` |

Khi backend chạy trong Docker mà dùng Ollama trên máy thật thì thay `localhost` bằng `host.docker.internal`.

## 6. Tìm cơ sở y tế

Dữ liệu từ OpenStreetMap, không cần key. Backend thử lần lượt 3 máy chủ Overpass, hỏng hết thì dùng Nominatim. Mạng chặn các máy chủ mặc định thì đặt `OVERPASS_URL` (nhiều địa chỉ cách nhau bằng dấu phẩy) hoặc `NOMINATIM_URL` trong file môi trường.
