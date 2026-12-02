// Route /api/chat: hỏi trợ lý AI và quản lý lịch sử trò chuyện.
const express = require('express');
const authMiddleware = require('../auth/authMiddleware');
const validate = require('../../middleware/validateMiddleware');
const idParam = require('../../middleware/idParamMiddleware');
const chatController = require('./chatController');
const { chatSchema, listConversationSchema } = require('./chatValidation');

const router = express.Router();

router.use(authMiddleware);

// :id phải là số nguyên dương
router.param('id', idParam);

router.post('/', validate(chatSchema), chatController.ask);

// Lịch sử chat (màn "Lịch sử trò chuyện" trong app)
router.get('/conversations', validate(listConversationSchema, 'query'), chatController.listConversations);
router.get('/conversations/:id', chatController.getConversation);
router.delete('/conversations/:id', chatController.deleteConversation);

module.exports = router;
