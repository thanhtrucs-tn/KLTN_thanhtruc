module.exports = {
  async up(queryInterface, Sequelize) {
    // Mỗi lần bấm "Cuộc trò chuyện mới" trên màn Trợ lý là một dòng ở đây
    await queryInterface.createTable('chat_conversations', {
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
      title: { type: Sequelize.STRING(80), allowNull: false },
      created_at: { type: Sequelize.DATE, allowNull: false },
      updated_at: { type: Sequelize.DATE, allowNull: false },
    });

    // Màn Lịch sử: lấy cuộc trò chuyện của 1 user, mới hỏi gần nhất trước
    await queryInterface.addIndex('chat_conversations', ['user_id', 'updated_at']);

    await queryInterface.createTable('chat_messages', {
      id: {
        type: Sequelize.INTEGER,
        primaryKey: true,
        autoIncrement: true,
      },
      conversation_id: {
        type: Sequelize.INTEGER,
        allowNull: false,
        references: { model: 'chat_conversations', key: 'id' },
        onDelete: 'CASCADE', // xóa cuộc trò chuyện thì xóa luôn tin nhắn
      },
      role: { type: Sequelize.STRING(10), allowNull: false },
      content: { type: Sequelize.TEXT, allowNull: false },
      created_at: { type: Sequelize.DATE, allowNull: false },
      updated_at: { type: Sequelize.DATE, allowNull: false },
    });

    await queryInterface.addIndex('chat_messages', ['conversation_id', 'id']);
  },

  async down(queryInterface) {
    await queryInterface.dropTable('chat_messages');
    await queryInterface.dropTable('chat_conversations');
  },
};
