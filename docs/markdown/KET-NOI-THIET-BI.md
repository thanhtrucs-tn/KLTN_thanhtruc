# Nối thiết bị thật với SOS Care

Có hai đường. **REST chạy được ngay.** MQTT mới có broker, còn thiếu phần backend nhận tin.

| Đường | Tình trạng |
|---|---|
| ESP32 → REST (HTTP) → backend | Dùng được ngay |
| ESP32 → MQTT → Mosquitto → backend | Broker xong, **backend chưa subscribe** |

Repo chưa có mã Arduino cho ESP32.

## 1. Chuẩn bị chung

1. Chạy backend (`npm run docker:up` trong thư mục `backend`).
2. ESP32 và laptop cùng một mạng Wi-Fi (ESP32 chỉ dùng Wi-Fi 2.4 GHz).
3. Lấy địa chỉ IPv4 của laptop:

```powershell
ipconfig
```

4. Cho phép cổng 8081 (REST) và 1883 (MQTT) trong Windows Firewall.
5. Trong app, thêm người thân và nhập **mã thiết bị** trùng với mã thiết bị sẽ gửi lên.

## 2. Cách A: gửi bằng REST (dùng được ngay)

| Việc | Đường dẫn | Dữ liệu bắt buộc |
|---|---|---|
| Bấm nút SOS | `POST /api/sos` | `deviceId`, `timestamp`, `latitude`, `longitude` |
| Té ngã, chỉ số bất thường | `POST /api/events` | như trên và `type`: `FALL_DETECTED`, `HEART_RATE_ALERT` hoặc `SPO2_ALERT` |
| Gửi vị trí | `POST /api/location` | `deviceId`, `timestamp`, `latitude`, `longitude` |
| Gửi trạng thái | `POST /api/device/status` | `deviceId`, `timestamp`, `batteryPercent` |
| Gửi riêng mức pin | `POST /api/device/battery` | `deviceId`, `timestamp`, `batteryPercent` |

Lưu ý:

- `timestamp` theo chuẩn ISO, ví dụ `2026-12-02T10:30:00Z`. ESP32 cần đồng bộ giờ qua NTP.
- Mã thiết bị mà backend dùng để ghép là `elderlyId`; không gửi `elderlyId` thì dùng `deviceId`.
- Nếu có đặt `DEVICE_TOKEN` thì gửi thêm header `X-Device-Token`.

Thử trước bằng laptop, chưa cần board (thay `ELDERLY-001` bằng mã đã ghép):

```powershell
$body = @{ deviceId = "ELDERLY-001"; timestamp = (Get-Date).ToUniversalTime().ToString("o"); latitude = 10.762622; longitude = 106.660172 } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri http://localhost:8081/api/sos -ContentType "application/json" -Body $body
```

App đang đăng nhập đúng tài khoản sẽ nhận cảnh báo ngay. Kết quả trả về có `delivered: false` nghĩa là mã chưa ghép với người thân nào.

## 3. Cách B: MQTT

### Đã có sẵn

- Broker Mosquitto trong Docker: cổng `1883` (TCP) và `9001` (WebSocket).
- Không cho đăng nhập ẩn danh. Tài khoản tạo bằng `npm run mqtt:setup` từ biến `MQTT_*`.
- Phân quyền topic ở `backend/mosquitto/config/acl`.
- Trang giả lập hộp SOS: `http://localhost:8081/simulator/`.

| Topic | Ai gửi | Nội dung |
|---|---|---|
| `esp32/sos/canhbao` | ESP32 | `{"device_id":"SOS_BOX_01","status":"EMERGENCY_SOS","lat":10.76,"lng":106.66,"msg":"..."}` |
| `esp32/sos/lenh` | backend | `OFF` (tắt còi) |

Cấu hình trên ESP32: máy chủ là IPv4 của laptop, cổng `1883`, tài khoản `MQTT_DEVICE_CODE` / `MQTT_DEVICE_PASSWORD`. Không gửi tin SOS dạng **retained**.

Xem tin ESP32 gửi lên:

```powershell
cd backend; npm run mqtt:sub
```

### Còn thiếu: cầu nối MQTT trong backend

Thư viện `mqtt` đã khai báo trong `backend/package.json` nhưng chưa có file nào dùng. Việc cần làm:

1. Tạo `backend/src/modules/device/mqttBridge.js`: nối `MQTT_URL`, subscribe `esp32/sos/canhbao`.
2. Đổi payload (`device_id`, `lat`, `lng`) về cùng dạng với `POST /api/sos` và kiểm tra bằng Joi.
3. Dùng lại các hàm trong `deviceDataService.js` để lưu cảnh báo, rồi `emitToUser(..., 'sos:alert', ...)`.
4. Khi cảnh báo được xác nhận, publish `OFF` vào `esp32/sos/lenh`.
5. Gọi bridge trong `server.js`, thêm test và thêm file test vào script `test:unit`.

App Flutter không cần sửa.

Trong app, mã thiết bị của người thân phải trùng `device_id` mà ESP32 gửi (ví dụ `SOS_BOX_01`).
