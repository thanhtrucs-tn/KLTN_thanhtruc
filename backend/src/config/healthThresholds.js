// Ngưỡng bất thường của các chỉ số sức khỏe: chỉ khai báo ở ĐÚNG MỘT chỗ này.
// Màn "Theo dõi sức khỏe" (GET /api/relatives/:id/health) dùng để tô đỏ số liệu và lọc "Chỉ vượt ngưỡng";
// API cũng trả bảng này về để app vẽ vùng bình thường trên biểu đồ, app không tự đặt ngưỡng riêng.
//
// Muốn chỉnh ngưỡng thì sửa số ở đây:
//   Nhịp tim : bất thường khi > 120 hoặc < 50 bpm
//   SpO2     : bất thường khi < 92 %
//   Nhiệt độ : bất thường khi >= 37.5 °C
// normal = khoảng bình thường để vẽ nền xám trên biểu đồ (không dùng để tô đỏ).
module.exports = {
  heartRate: { unit: 'bpm', low: 50, high: 120, normal: [60, 100] },
  spo2: { unit: '%', low: 92, high: null, normal: [95, 100] },
  temperature: { unit: '°C', low: null, high: 37.5, highInclusive: true, normal: [36.1, 37.2] },
};
