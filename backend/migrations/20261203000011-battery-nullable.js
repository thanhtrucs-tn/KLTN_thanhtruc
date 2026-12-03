'use strict';

// Cho phép battery_percent để trống: thiết bị chưa đo được pin vẫn lưu được trạng thái kết nối.
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.changeColumn('device_statuses', 'battery_percent', {
      type: Sequelize.SMALLINT,
      allowNull: true,
    });
  },

  async down(queryInterface, Sequelize) {
    // Dòng không có pin phải đổi thành 0 thì cột mới bắt buộc lại được
    await queryInterface.sequelize.query('UPDATE device_statuses SET battery_percent = 0 WHERE battery_percent IS NULL');
    await queryInterface.changeColumn('device_statuses', 'battery_percent', {
      type: Sequelize.SMALLINT,
      allowNull: false,
    });
  },
};
