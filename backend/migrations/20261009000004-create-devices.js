module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('devices', {
      id: {
        type: Sequelize.INTEGER,
        primaryKey: true,
        autoIncrement: true,
      },
      device_code: {
        type: Sequelize.STRING(100),
        allowNull: false,
        unique: true,
      },
      relative_id: {
        type: Sequelize.INTEGER,
        unique: true, // 1 người già chỉ ghép 1 thiết bị
        references: { model: 'relatives', key: 'id' },
        onDelete: 'SET NULL', // xóa người già thì thiết bị trở về trạng thái "chưa ghép"
      },
      status: { type: Sequelize.STRING(20), allowNull: false, defaultValue: 'active' },
      last_seen_at: { type: Sequelize.DATE },
      created_at: { type: Sequelize.DATE, allowNull: false },
      updated_at: { type: Sequelize.DATE, allowNull: false },
    });
  },

  async down(queryInterface) {
    await queryInterface.dropTable('devices');
  },
};
