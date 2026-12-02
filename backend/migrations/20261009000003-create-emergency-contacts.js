module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('emergency_contacts', {
      id: {
        type: Sequelize.INTEGER,
        primaryKey: true,
        autoIncrement: true,
      },
      relative_id: {
        type: Sequelize.INTEGER,
        allowNull: false,
        references: { model: 'relatives', key: 'id' },
        onDelete: 'CASCADE', // xóa người già thì xóa luôn liên hệ khẩn cấp
      },
      name: { type: Sequelize.STRING(100), allowNull: false },
      phone: { type: Sequelize.STRING(20), allowNull: false },
      relationship: { type: Sequelize.STRING(50) },
      created_at: { type: Sequelize.DATE, allowNull: false },
      updated_at: { type: Sequelize.DATE, allowNull: false },
    });

    await queryInterface.addIndex('emergency_contacts', ['relative_id']);
  },

  async down(queryInterface) {
    await queryInterface.dropTable('emergency_contacts');
  },
};
