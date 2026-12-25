# Kiến trúc và cách đọc code

## 1. Một cảnh báo SOS đi qua những đâu

1. Thiết bị gọi `POST /api/sos` (kèm mã thiết bị và tọa độ).
2. `backend/src/modules/device/deviceController.js` tìm thiết bị theo mã, tìm người thân đang ghép và tài khoản đang theo dõi.
3. Backend lưu một dòng vào bảng `alerts`.
4. `backend/src/sockets/socketHandler.js` gửi sự kiện `sos:alert` vào phòng `user:<id>` của đúng tài khoản đó.
5. App nhận ở `frontend/lib/services/realtime/device_event_service.dart`, đổi thành `AlertModel`, đưa vào `AppState` và hiện thông báo.
6. Khung app (`frontend/lib/app/main_shell.dart`) thấy có cảnh báo khẩn cấp thì tự mở `alert_detail_screen.dart`, dù người dùng đang ở tab nào.
7. Người chăm sóc bấm "Xác nhận đã nhận cảnh báo", app gọi `PATCH /api/alerts/:id/acknowledge`.

Thiết bị **chưa ghép** với người thân nào thì backend trả `delivered: false` và không tạo cảnh báo.

## 2. App Flutter (`frontend/lib`)

`main.dart` giống `index.html` của web: là cửa vào, chỉ cấu hình địa chỉ server và khôi phục phiên đăng nhập rồi gọi `MyApp`. Giao diện không viết ở đây.

| Thư mục | Vai trò | Hiểu đơn giản |
|---|---|---|
| `main.dart` | Điểm khởi động | Chuẩn bị rồi chạy app |
| `app/` | Khung của app | `MyApp`, cổng kiểm tra đăng nhập, thanh 5 tab |
| `theme/` | Phong cách chung | Màu, icon, kiểu chữ, theme sáng và tối |
| `ui/` | Mảnh giao diện dùng chung | Nút, thẻ, khung màn hình, ảnh đại diện, mascot |
| `features/` | Từng chức năng (11 thư mục: alerts, auth, chat, device, health, help, home, map, onboarding, relatives, settings) | Mỗi chức năng một thư mục, chứa màn hình của nó |
| `services/` | Nói chuyện với bên ngoài | Gọi API, socket, thông báo, lưu token |
| `core/` | Lõi dữ liệu | `state/` (state toàn cục), `models/` (khuôn dữ liệu), `l10n/` (chữ đa ngôn ngữ) |

### Bên trong một chức năng

```text
features/home/
  home_screen.dart     Màn hình chính của chức năng (file đuôi _screen)
  widgets/             Các mảnh chỉ chức năng này dùng
  utils/               Hàm tính toán, định dạng (nếu có)
```

Quy tắc đặt file mới: dùng ở **một** chức năng thì để trong `features/<chức năng>/widgets/`; dùng ở **nhiều** chức năng và không gắn với nghiệp vụ nào thì để trong `ui/`. Một file dài quá thì tách phần giao diện ra `widgets/`, còn phần xử lý (gọi API, lưu, mở màn khác) giữ ở file `_screen`.

### Thư mục `services/`

| Thư mục con | File | Việc làm |
|---|---|---|
| `api/` | `api_client.dart` | Gọi REST, gắn token, tự làm mới phiên. Các service khác đều đi qua đây |
| | `relatives_api_service.dart`, `alerts_api_service.dart`, `chat_api_service.dart`, `facilities_api_service.dart` | Mỗi file ứng với một nhóm API của backend |
| `auth/` | `auth_service.dart`, `google_auth_service.dart`, `token_storage.dart` | Đăng nhập, đăng nhập Google, lưu token |
| `realtime/` | `socket_io_service.dart`, `device_event_service.dart`, `device_event_mapper.dart`, `notification_service.dart` | Nhận sự kiện từ server và hiện thông báo |
| `location/` | `address_service.dart` | Đổi tọa độ thành địa chỉ, tìm địa chỉ |

### Màn hình nằm ở file nào

Đường dẫn tính từ `frontend/lib/`.

| Màn hình | File |
|---|---|
| Khung 5 tab | `app/main_shell.dart`, `app/sos_bottom_nav.dart` |
| Tab Bản đồ và tab Sức khỏe (chọn người thân) | `app/relative_tab.dart` |
| Đăng nhập / Đăng ký | `features/auth/login_screen.dart`, `register_screen.dart` |
| Trang chủ | `features/home/home_screen.dart` |
| Bản đồ / Ghim vị trí nhà | `features/map/map_view_screen.dart`, `set_home_screen.dart` |
| Bước chân | `features/health/steps_screen.dart` |
| Lịch sử cảnh báo | `features/alerts/alerts_screen.dart` |
| Chi tiết cảnh báo khẩn cấp | `features/alerts/alert_detail_screen.dart` |
| Báo động từ xa | `features/alerts/remote_sos_screen.dart` |
| Chi tiết / sửa người thân | `features/relatives/elderly_detail_screen.dart`, `edit_relative_screen.dart` |
| Danh bạ khẩn cấp | `features/relatives/emergency_contacts_screen.dart` |
| Quản lý thiết bị | `features/device/device_management_screen.dart` |
| Chi tiết / cài đặt / lịch sử / firmware thiết bị | `features/device/device_detail_screen.dart`, `device_settings_screen.dart`, `device_history_screen.dart`, `device_firmware_screen.dart` |
| Quét QR | `features/device/qr_scan_screen.dart` |
| Đổ chuông thiết bị / Nghe xung quanh (mô phỏng) | `features/device/ringing_device_screen.dart`, `ambient_listen_screen.dart` |
| Trợ lý AI / Lịch sử trò chuyện | `features/chat/ai_chat_screen.dart`, `chat_history_screen.dart` |
| Nút AI nổi (mascot, góc dưới phải) | `features/chat/widgets/ai_chat_fab.dart`, gắn vào `app/main_shell.dart` |
| Sổ tay hướng dẫn trong app | `features/help/help_screen.dart`, `help_book_screen.dart`, nội dung ở `help_content.dart` |
| Tour hướng dẫn lần đầu | `features/onboarding/` (`tour_overlay.dart` vẽ lớp phủ, `tour_keys.dart` neo vào widget, `tour_storage.dart` nhớ đã xem) |
| Cài đặt / Hồ sơ | `features/settings/settings_screen.dart`, `profile_screen.dart` |

### Quy ước bắt buộc (có test kiểm tra)

- Màu chỉ khai báo trong `theme/app_colors.dart`.
- Icon chỉ khai báo trong `theme/app_icons.dart`, dùng kiểu Solid và hiển thị bằng `AppIcon`. Thêm icon mới thì thêm vào `test/design_system_test.dart`.
- Chữ hiển thị đặt trong `core/l10n/localization.dart` (tiếng Việt và tiếng Anh). Một số màn cũ còn ghi chữ trực tiếp, sửa màn nào thì chuyển luôn.
- Không dùng emoji trong giao diện.

### State toàn cục

`core/state/app_state.dart` là một đối tượng duy nhất giữ người dùng, danh sách người thân, danh sách cảnh báo, cài đặt và tab đang mở. Dữ liệu đổi thì nó gọi `notifyListeners()`, màn hình đang nghe sẽ tự vẽ lại.

Trạng thái của một người thân (`safe`, `warning`, `critical`) được **tính lại trong app** từ các cảnh báo chưa xử lý.

## 3. Backend (`backend/src`)

Mỗi nghiệp vụ là một thư mục trong `modules/`:

| Module | Việc làm |
|---|---|
| `auth` | Đăng ký, đăng nhập, Google, làm mới phiên, hồ sơ, ảnh đại diện |
| `relative` | Người thân, danh bạ khẩn cấp |
| `alert` | Lịch sử cảnh báo |
| `device` | Nhận dữ liệu từ thiết bị |
| `facility` | Tìm bệnh viện, phòng khám gần một tọa độ (dữ liệu OpenStreetMap) |
| `chat` | Trợ lý AI |
| `health` | Thống kê số đo sức khỏe (app hiện chưa gọi) |

Trong mỗi module: `xxxRoutes.js` (đường dẫn) → `xxxValidation.js` (kiểm tra dữ liệu vào) → `xxxController.js` (xử lý) → model (bảng trong DB).

### Bảng trong cơ sở dữ liệu

| Bảng | Lưu gì |
|---|---|
| `users` | Tài khoản người chăm sóc |
| `refresh_tokens` | Phiên đăng nhập |
| `relatives` | Người thân được theo dõi |
| `emergency_contacts` | Danh bạ khẩn cấp |
| `devices` | Thiết bị, mã thiết bị và người đang ghép |
| `locations` | Vị trí thiết bị gửi lên |
| `device_statuses` | Pin, kết nối, số đo |
| `alerts` | Cảnh báo |
| `chat_conversations`, `chat_messages` | Lịch sử trợ lý AI |

Đổi cấu trúc bảng bằng cách **thêm file migration mới** trong `backend/migrations/`, không sửa file cũ.

## 4. Từ điển thuật ngữ trong code

| Tên trong code | Nghĩa tiếng Việt |
|---|---|
| caregiver | Người chăm sóc (người dùng app) |
| relative / elderly | Người thân được theo dõi (người cao tuổi) |
| wearable device, deviceElderlyId, deviceCode | Thiết bị đeo và mã của nó |
| alert | Cảnh báo |
| urgency: critical / warning | Mức độ: khẩn cấp / cần lưu ý |
| acknowledge | Xác nhận đã xử lý |
| read / unread | Đã đọc / chưa đọc |
| fall | Té ngã |
| vital | Chỉ số cơ thể |
| facility | Cơ sở y tế |
| contact | Liên hệ khẩn cấp |
| session, access token, refresh token | Phiên đăng nhập, thẻ ngắn hạn, thẻ để xin thẻ mới |
| screen / widget | Màn hình / mảnh giao diện |
| service | Lớp gọi ra bên ngoài (server, thiết bị, hệ điều hành) |
| model | Khuôn dữ liệu |
| state | Dữ liệu app đang giữ |
| route | Đường dẫn API |
| controller | Hàm xử lý một request |
| middleware | Bước kiểm tra chạy trước controller |
| validation / schema | Quy tắc kiểm tra dữ liệu gửi lên |
| migration | File tạo hoặc đổi bảng |
| emit / socket event | Gửi sự kiện realtime |

## 5. Muốn sửa gì thì mở đâu

| Việc cần làm | Mở file |
|---|---|
| Đổi chữ trên giao diện | `frontend/lib/core/l10n/localization.dart` |
| Đổi màu | `frontend/lib/theme/app_colors.dart` |
| Sửa giao diện một màn | Mở thư mục chức năng trong `frontend/lib/features/` (xem bảng ở mục 2) |
| Sửa nội dung Sổ tay hoặc các bước tour | `features/help/help_content.dart`, `features/onboarding/tour_step.dart` (chữ nằm trong `localization.dart`) |
| Thêm API mới | Thư mục module trong `backend/src/modules/`, gắn route ở `backend/src/routes.js`, thêm hàm gọi ở `frontend/lib/services/` |
| Thêm loại cảnh báo từ thiết bị | `deviceValidation.js`, `deviceDataService.js` và `device_event_service.dart` |
| Đổi nhà cung cấp AI | Chỉ sửa 3 biến `AI_*` trong file môi trường |
