module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('alerts', {
      id: {
        type: Sequelize.INTEGER,
        primaryKey: true,
        autoIncrement: true,
      },
      user_id: {
        type: Sequelize.INTEGER,
        allowNull: false,
        references: { model: 'users', key: 'id' },
        onDelete: 'CASCADE',
      },
      relative_id: {
        type: Sequelize.INTEGER,
        references: { model: 'relatives', key: 'id' },
        onDelete: 'CASCADE', // xóa người già thì xóa luôn cảnh báo của người đó
      },
      device_id: {
        type: Sequelize.INTEGER,
        references: { model: 'devices', key: 'id' },
        onDelete: 'SET NULL', // xóa thiết bị vẫn giữ lại cảnh báo cũ
      },
      type: { type: Sequelize.STRING(20), allowNull: false },
      urgency: { type: Sequelize.STRING(20), allowNull: false },
      message: { type: Sequelize.TEXT, allowNull: false },
      location_name: { type: Sequelize.STRING(255) },
      latitude: { type: Sequelize.DOUBLE },
      longitude: { type: Sequelize.DOUBLE },
      timestamp: { type: Sequelize.DATE, allowNull: false },
      acknowledged: { type: Sequelize.BOOLEAN, allowNull: false, defaultValue: false },
      is_read: { type: Sequelize.BOOLEAN, allowNull: false, defaultValue: false },
      created_at: { type: Sequelize.DATE, allowNull: false },
      updated_at: { type: Sequelize.DATE, allowNull: false },
    });

    // Màn hình cảnh báo: lấy cảnh báo của 1 user, mới nhất trước
    await queryInterface.addIndex('alerts', ['user_id', 'timestamp']);
  },

  async down(queryInterface) {
    await queryInterface.dropTable('alerts');
  },
};
