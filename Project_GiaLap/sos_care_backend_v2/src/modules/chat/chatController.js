const { Op } = require('sequelize');
const { sequelize, ChatConversation, ChatMessage } = require('../../models');
const AppError = require('../../utils/AppError');
const { success } = require('../../utils/response');
const aiService = require('./aiService');

// Vai trò của chatbot. Chưa cho AI đọc dữ liệu người thân nên chỉ trả lời kiến thức chung.
const SYSTEM_PROMPT = [
  'Bạn là trợ lý của ứng dụng SOS Care, giúp người thân chăm sóc người cao tuổi từ xa.',
  'Trả lời bằng tiếng Việt, ngắn gọn, rõ ràng, giọng thân thiện.',
  'Có thể hướng dẫn cách dùng ứng dụng, thiết bị nút SOS và sơ cứu cơ bản.',
  'Không chẩn đoán bệnh, không kê đơn thuốc. Khi có dấu hiệu nguy hiểm',
  '(ngất, khó thở, đau ngực, chảy máu nhiều...) hãy khuyên gọi ngay 115 hoặc đưa đến cơ sở y tế gần nhất.',
  'Nếu không biết thông tin của người dùng thì nói thẳng là chưa có, đừng bịa.',
  // Quy ước định dạng: app tự hiển thị in đậm, danh sách và tô ĐỎ phần nằm giữa ==...==
  'Định dạng: dùng **in đậm** cho tên bước hoặc ý chính.',
  'Khi liệt kê các bước, mỗi bước viết trên một dòng riêng, bắt đầu bằng "1. ", "2. "...',
  'Không dùng bảng, không dùng tiêu đề #, không dùng emoji.',
  'Bọc trong ==...== CHỈ những cụm người dùng tuyệt đối không được bỏ qua:',
  'cảnh báo nguy hiểm, việc phải làm ngay (ví dụ ==gọi ngay 115==), điều cấm làm,',
  'hoặc số liệu ngưỡng nguy hiểm (ví dụ ==nhịp tim trên 120 lần/phút==).',
  'Mỗi câu trả lời dùng ==...== tối đa 2 lần, mỗi lần chỉ một cụm ngắn dưới 12 chữ, không bọc cả câu dài;',
  'câu trả lời bình thường không có gì nguy hiểm thì không dùng ==...==.',
].join(' ');

// Số tin nhắn gần nhất gửi kèm cho AI làm ngữ cảnh
const HISTORY_LIMIT = 10;
const TITLE_MAX = 60;

// Tiêu đề = câu hỏi đầu tiên, gộp khoảng trắng, dài quá thì cắt ở ranh giới từ
function makeTitle(message) {
  const text = message.replace(/\s+/g, ' ').trim();
  if (text.length <= TITLE_MAX) return text;
  const cut = text.slice(0, TITLE_MAX);
  const lastSpace = cut.lastIndexOf(' ');
  return `${(lastSpace > TITLE_MAX / 2 ? cut.slice(0, lastSpace) : cut).trim()}…`;
}

// Chỉ lấy được cuộc trò chuyện của chính tài khoản đang đăng nhập
async function findOwnConversation(userId, id) {
  const conversation = await ChatConversation.findOne({ where: { id, userId } });
  if (!conversation) {
    throw new AppError('Không tìm thấy cuộc trò chuyện', 404);
  }
  return conversation;
}

// POST /api/chat   body: { message, conversationId? }
// Chạy sau authMiddleware nên chỉ người đã đăng nhập mới gọi được (tránh bị dùng key AI miễn phí).
// Trả về { reply, conversationId, truncated }.
async function ask(req, res, next) {
  try {
    const { message, conversationId, history } = req.body;
    const userId = req.user.id;

    let conversation = null;
    let context;
    if (conversationId) {
      conversation = await findOwnConversation(userId, conversationId);
      const recent = await ChatMessage.findAll({
        where: { conversationId: conversation.id },
        order: [['id', 'DESC']],
        limit: HISTORY_LIMIT,
      });
      context = recent.reverse().map((m) => ({ role: m.role, content: m.content }));
    } else {
      // App bản cũ còn gửi history; bản mới không gửi thì là cuộc trò chuyện mới
      context = history.slice(-HISTORY_LIMIT);
    }

    const { reply, truncated } = await aiService.chat([
      { role: 'system', content: SYSTEM_PROMPT },
      ...context,
      { role: 'user', content: message },
    ]);

    // Câu trả lời vẫn bị cắt sau khi thử lại: vẫn cho người dùng xem, nhưng không lưu bản thiếu vào lịch sử
    if (truncated) {
      return success(res, {
        reply,
        conversationId: conversation ? conversation.id : null,
        truncated: true,
      }, 'Câu trả lời của AI có thể chưa đầy đủ');
    }

    // Chỉ lưu khi AI trả lời được, để lịch sử không có câu hỏi mồ côi
    await sequelize.transaction(async (transaction) => {
      if (!conversation) {
        conversation = await ChatConversation.create(
          { userId, title: makeTitle(message) },
          { transaction },
        );
      } else {
        // Đẩy cuộc trò chuyện lên đầu màn Lịch sử
        conversation.changed('updatedAt', true);
        await conversation.save({ transaction });
      }
      await ChatMessage.bulkCreate([
        { conversationId: conversation.id, role: 'user', content: message },
        { conversationId: conversation.id, role: 'assistant', content: reply },
      ], { transaction });
    });

    return success(res, { reply, conversationId: conversation.id, truncated: false }, 'Trả lời từ AI');
  } catch (err) {
    next(err);
  }
}

// GET /api/chat/conversations?q=&limit=50&offset=0
// Mỗi dòng: id, title, preview (câu trả lời cuối của AI), hasWarning (AI từng dùng ==...== cảnh báo),
// messageCount, createdAt, updatedAt. Mới hỏi gần nhất trước.
async function listConversations(req, res, next) {
  try {
    const { q, limit, offset } = req.query;
    const where = { userId: req.user.id };
    const replacements = {};

    // Tìm trong tiêu đề và nội dung tin nhắn. Thoát % _ \ để người dùng gõ "50%" không thành ký tự đại diện.
    if (q) {
      replacements.q = `%${q.replace(/[\\%_]/g, '\\$&')}%`;
      where[Op.or] = [
        sequelize.literal('"ChatConversation"."title" ILIKE :q'),
        sequelize.literal(`EXISTS (SELECT 1 FROM chat_messages m
          WHERE m.conversation_id = "ChatConversation"."id" AND m.content ILIKE :q)`),
      ];
    }

    const conversations = await ChatConversation.findAll({
      where,
      replacements,
      attributes: [
        'id',
        'title',
        'createdAt',
        'updatedAt',
        [sequelize.literal(`(SELECT LEFT(m.content, 300) FROM chat_messages m
          WHERE m.conversation_id = "ChatConversation"."id" AND m.role = 'assistant'
          ORDER BY m.id DESC LIMIT 1)`), 'preview'],
        [sequelize.literal(`(SELECT COUNT(*)::int FROM chat_messages m
          WHERE m.conversation_id = "ChatConversation"."id")`), 'messageCount'],
        [sequelize.literal(`EXISTS (SELECT 1 FROM chat_messages m
          WHERE m.conversation_id = "ChatConversation"."id" AND m.role = 'assistant'
          AND m.content LIKE '%==%==%')`), 'hasWarning'],
      ],
      order: [['updatedAt', 'DESC'], ['id', 'DESC']],
      limit,
      offset,
    });

    return success(res, conversations, 'Lịch sử trò chuyện');
  } catch (err) {
    next(err);
  }
}

// GET /api/chat/conversations/:id   → cuộc trò chuyện kèm toàn bộ tin nhắn, cũ trước mới sau
async function getConversation(req, res, next) {
  try {
    const conversation = await findOwnConversation(req.user.id, req.params.id);
    const messages = await ChatMessage.findAll({
      where: { conversationId: conversation.id },
      attributes: ['id', 'role', 'content', 'createdAt'],
      order: [['id', 'ASC']],
    });

    return success(res, {
      id: conversation.id,
      title: conversation.title,
      createdAt: conversation.createdAt,
      updatedAt: conversation.updatedAt,
      messages,
    }, 'Chi tiết cuộc trò chuyện');
  } catch (err) {
    next(err);
  }
}

// DELETE /api/chat/conversations/:id   (tin nhắn bị xóa theo nhờ ON DELETE CASCADE)
async function deleteConversation(req, res, next) {
  try {
    const conversation = await findOwnConversation(req.user.id, req.params.id);
    await conversation.destroy();
    return success(res, { id: conversation.id }, 'Đã xóa cuộc trò chuyện');
  } catch (err) {
    next(err);
  }
}

module.exports = { ask, listConversations, getConversation, deleteConversation, makeTitle };
