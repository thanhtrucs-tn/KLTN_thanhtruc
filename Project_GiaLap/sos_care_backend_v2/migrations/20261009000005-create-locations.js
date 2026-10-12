module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('locations', {
      id: {
        type: Sequelize.INTEGER,
        primaryKey: true,
        autoIncrement: true,
      },
      device_id: {
        type: Sequelize.INTEGER,
        allowNull: false,
        references: { model: 'devices', key: 'id' },
        onDelete: 'CASCADE',
      },
      latitude: { type: Sequelize.DOUBLE, allowNull: false },
      longitude: { type: Sequelize.DOUBLE, allowNull: false },
      timestamp: { type: Sequelize.DATE, allowNull: false },
      created_at: { type: Sequelize.DATE, allowNull: false },
    });

    // Câu hỏi hay gặp nhất: "vị trí mới nhất của thiết bị X"
    // → lọc theo device_id rồi sắp xếp theo timestamp, nên index gộp 2 cột này.
    await queryInterface.addIndex('locations', ['device_id', 'timestamp']);
  },

  async down(queryInterface) {
    await queryInterface.dropTable('locations');
  },
};
