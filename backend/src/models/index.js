// Nạp mọi model và khai báo quan hệ giữa các bảng. Nơi khác require model từ file này.
const { sequelize } = require('../config/database');

const User = require('../modules/auth/User');
const RefreshToken = require('../modules/auth/RefreshToken');
const Relative = require('../modules/relative/Relative');
const EmergencyContact = require('../modules/relative/EmergencyContact');
const Device = require('../modules/device/Device');
const Location = require('../modules/device/Location');
const DeviceStatus = require('../modules/device/DeviceStatus');
const Alert = require('../modules/alert/Alert');
const ChatConversation = require('../modules/chat/ChatConversation');
const ChatMessage = require('../modules/chat/ChatMessage');

// Quan hệ giữa các bảng.
// hasMany / hasOne đặt ở phía "cha", belongsTo đặt ở phía "con" (bảng có cột khóa ngoại).
// "as" là tên dùng khi include, ví dụ: Relative.findAll({ include: ['contacts', 'device'] })

// 1 User có nhiều phiên đăng nhập (refresh token), mỗi thiết bị một phiên
User.hasMany(RefreshToken, { foreignKey: 'userId', as: 'refreshTokens' });
RefreshToken.belongsTo(User, { foreignKey: 'userId', as: 'user' });

// 1 User có nhiều Relative
User.hasMany(Relative, { foreignKey: 'userId', as: 'relatives' });
Relative.belongsTo(User, { foreignKey: 'userId', as: 'user' });

// 1 Relative có nhiều EmergencyContact
Relative.hasMany(EmergencyContact, { foreignKey: 'relativeId', as: 'contacts' });
EmergencyContact.belongsTo(Relative, { foreignKey: 'relativeId', as: 'relative' });

// 1 Relative có tối đa 1 Device
Relative.hasOne(Device, { foreignKey: 'relativeId', as: 'device' });
Device.belongsTo(Relative, { foreignKey: 'relativeId', as: 'relative' });

// 1 Device có nhiều Location và nhiều DeviceStatus
Device.hasMany(Location, { foreignKey: 'deviceId', as: 'locations' });
Location.belongsTo(Device, { foreignKey: 'deviceId', as: 'device' });

Device.hasMany(DeviceStatus, { foreignKey: 'deviceId', as: 'statuses' });
DeviceStatus.belongsTo(Device, { foreignKey: 'deviceId', as: 'device' });

// Alert thuộc về 1 User, có thể gắn với 1 Relative và 1 Device
User.hasMany(Alert, { foreignKey: 'userId', as: 'alerts' });
Alert.belongsTo(User, { foreignKey: 'userId', as: 'user' });

Relative.hasMany(Alert, { foreignKey: 'relativeId', as: 'alerts' });
Alert.belongsTo(Relative, { foreignKey: 'relativeId', as: 'relative' });

Device.hasMany(Alert, { foreignKey: 'deviceId', as: 'alerts' });
Alert.belongsTo(Device, { foreignKey: 'deviceId', as: 'device' });

// Lịch sử chat với trợ lý AI: 1 User có nhiều cuộc trò chuyện, mỗi cuộc có nhiều tin nhắn
User.hasMany(ChatConversation, { foreignKey: 'userId', as: 'chatConversations' });
ChatConversation.belongsTo(User, { foreignKey: 'userId', as: 'user' });

ChatConversation.hasMany(ChatMessage, { foreignKey: 'conversationId', as: 'messages' });
ChatMessage.belongsTo(ChatConversation, { foreignKey: 'conversationId', as: 'conversation' });

module.exports = {
  sequelize,
  User,
  RefreshToken,
  Relative,
  EmergencyContact,
  Device,
  Location,
  DeviceStatus,
  Alert,
  ChatConversation,
  ChatMessage,
};
