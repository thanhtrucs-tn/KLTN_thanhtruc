const Joi = require('joi');

// Body của POST /api/chat
//   message        : câu hỏi mới của người dùng
//   conversationId : hỏi tiếp trong cuộc trò chuyện cũ; không gửi thì server tạo cuộc mới
//   history        : field của app bản cũ (trước khi có lịch sử chat). Vẫn nhận để app cũ không bị lỗi 400,
//                    nhưng chỉ dùng khi không có conversationId; bản mới server tự lấy ngữ cảnh từ DB.
const chatSchema = Joi.object({
  message: Joi.string().trim().min(1).max(2000).required(),
  conversationId: Joi.number().integer().positive().allow(null),
  history: Joi.array()
    .items(Joi.object({
      role: Joi.string().valid('user', 'assistant').required(),
      content: Joi.string().trim().max(4000).required(),
    }))
    .max(20)
    .default([]),
});

// Query của GET /api/chat/conversations?q=ngã&limit=50&offset=0
const listConversationSchema = Joi.object({
  q: Joi.string().trim().max(100).allow(''),
  limit: Joi.number().integer().min(1).max(100).default(50),
  offset: Joi.number().integer().min(0).default(0),
});

module.exports = { chatSchema, listConversationSchema };
