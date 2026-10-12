module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('device_statuses', {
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
      battery_percent: { type: Sequelize.SMALLINT, allowNull: false },
      heart_rate_bpm: { type: Sequelize.SMALLINT },
      spo2_percent: { type: Sequelize.SMALLINT },
      is_online: { type: Sequelize.BOOLEAN, allowNull: false, defaultValue: true },
      timestamp: { type: Sequelize.DATE, allowNull: false },
      created_at: { type: Sequelize.DATE, allowNull: false },
    });

    await queryInterface.addIndex('device_statuses', ['device_id', 'timestamp']);
  },

  async down(queryInterface) {
    await queryInterface.dropTable('device_statuses');
  },
};
