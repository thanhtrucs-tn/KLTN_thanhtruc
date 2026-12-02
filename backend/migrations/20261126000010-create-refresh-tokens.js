// Migration: tạo bảng refresh_tokens (phiên đăng nhập dài hạn).
// Chỉ lưu BẢN BĂM (SHA-256) của refresh token, không lưu token gốc,
// nên lộ DB cũng không dùng được token để đăng nhập.
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('refresh_tokens', {
      id: {
        type: Sequelize.INTEGER,
        primaryKey: true,
        autoIncrement: true,
      },
      user_id: {
        type: Sequelize.INTEGER,
        allowNull: false,
        references: { model: 'users', key: 'id' },
        onDelete: 'CASCADE', // xóa tài khoản thì xóa luôn các phiên
      },
      token_hash: { type: Sequelize.STRING(64), allowNull: false, unique: true },
      // Các token sinh ra từ cùng một lần đăng nhập có chung family_id.
      // Token cũ đã dùng mà bị dùng lại = có thể bị đánh cắp → thu hồi cả family.
      family_id: { type: Sequelize.STRING(36), allowNull: false },
      // true = người dùng tick "Ghi nhớ đăng nhập" (sống 30 ngày); false = phiên ngắn (1 ngày)
      remember: { type: Sequelize.BOOLEAN, allowNull: false, defaultValue: false },
      expires_at: { type: Sequelize.DATE, allowNull: false },
      revoked_at: { type: Sequelize.DATE },
      user_agent: { type: Sequelize.STRING(255) },
      created_at: { type: Sequelize.DATE, allowNull: false },
      updated_at: { type: Sequelize.DATE, allowNull: false },
    });

    await queryInterface.addIndex('refresh_tokens', ['user_id']);
    await queryInterface.addIndex('refresh_tokens', ['family_id']);
    await queryInterface.addIndex('refresh_tokens', ['expires_at']);
  },

  async down(queryInterface) {
    await queryInterface.dropTable('refresh_tokens');
  },
};
