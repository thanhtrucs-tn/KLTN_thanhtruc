const { DataTypes } = require('sequelize');
const { sequelize } = require('../../config/database');

// Một tin nhắn trong cuộc trò chuyện: câu hỏi của người dùng hoặc câu trả lời của AI
const ChatMessage = sequelize.define(
  'ChatMessage',
  {
    id: {
      type: DataTypes.INTEGER,
      primaryKey: true,
      autoIncrement: true,
    },
    conversationId: {
      type: DataTypes.INTEGER,
      allowNull: false,
    },
    role: {
      type: DataTypes.STRING(10),
      allowNull: false,
      validate: { isIn: [['user', 'assistant']] },
    },
    content: {
      type: DataTypes.TEXT,
      allowNull: false,
    },
  },
  {
    tableName: 'chat_messages',
  },
);

module.exports = ChatMessage;
