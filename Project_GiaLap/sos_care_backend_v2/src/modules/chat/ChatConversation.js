const { DataTypes } = require('sequelize');
const { sequelize } = require('../../config/database');

// Một cuộc trò chuyện với trợ lý AI (màn "Trợ lý chăm sóc sức khỏe").
// updated_at đổi mỗi lần hỏi thêm, nên màn Lịch sử sắp theo cột này.
const ChatConversation = sequelize.define(
  'ChatConversation',
  {
    id: {
      type: DataTypes.INTEGER,
      primaryKey: true,
      autoIncrement: true,
    },
    userId: {
      type: DataTypes.INTEGER,
      allowNull: false,
    },
    // Câu hỏi đầu tiên, cắt ngắn để hiện trên màn Lịch sử
    title: {
      type: DataTypes.STRING(80),
      allowNull: false,
    },
  },
  {
    tableName: 'chat_conversations',
  },
);

module.exports = ChatConversation;
