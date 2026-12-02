module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('relatives', {
      id: {
        type: Sequelize.INTEGER,
        primaryKey: true,
        autoIncrement: true,
      },
      user_id: {
        type: Sequelize.INTEGER,
        allowNull: false,
        references: { model: 'users', key: 'id' },
        onDelete: 'CASCADE', // xóa tài khoản thì xóa luôn người già của tài khoản đó
      },
      name: { type: Sequelize.STRING(255), allowNull: false },
      avatar: { type: Sequelize.STRING(255) },
      age: { type: Sequelize.INTEGER },
      address: { type: Sequelize.STRING(255) },
      safe_zone_lat: { type: Sequelize.DOUBLE },
      safe_zone_lng: { type: Sequelize.DOUBLE },
      safe_zone_radius: { type: Sequelize.DOUBLE, allowNull: false, defaultValue: 500 },
      created_at: { type: Sequelize.DATE, allowNull: false },
      updated_at: { type: Sequelize.DATE, allowNull: false },
    });

    // Danh sách người già luôn lọc theo user_id
    await queryInterface.addIndex('relatives', ['user_id']);
  },

  async down(queryInterface) {
    await queryInterface.dropTable('relatives');
  },
};
