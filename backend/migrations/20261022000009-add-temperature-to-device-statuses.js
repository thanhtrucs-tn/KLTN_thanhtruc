module.exports = {
  async up(queryInterface, Sequelize) {
    // Nhiệt độ cơ thể (°C) thiết bị gửi kèm trạng thái. Để trống được: dữ liệu cũ và thiết bị chưa có cảm biến.
    // Dùng REAL (không dùng DECIMAL) để PostgreSQL trả về số, không trả chuỗi.
    await queryInterface.addColumn('device_statuses', 'temperature_c', { type: Sequelize.REAL });
  },

  async down(queryInterface) {
    await queryInterface.removeColumn('device_statuses', 'temperature_c');
  },
};
