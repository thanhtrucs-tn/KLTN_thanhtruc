// Unit test cho chatbot (không cần DB, không cần mạng: fetch được thay bằng hàm giả).
// Chạy: npm run test:unit
const { test, beforeEach, afterEach } = require('node:test');
const assert = require('node:assert');
const config = require('../../src/config/config');
const aiService = require('../../src/modules/chat/aiService');
const { makeTitle } = require('../../src/modules/chat/chatController');

const realFetch = globalThis.fetch;
const realAi = { ...config.ai };
let requests = [];

// Mỗi lần gọi AI lấy câu trả lời kế tiếp trong danh sách: [nội dung, finish_reason] hoặc số = mã lỗi HTTP
function mockReplies(...replies) {
  globalThis.fetch = async (url, opts) => {
    requests.push(JSON.parse(opts.body));
    const next = replies.shift();
    if (typeof next === 'number') {
      return { ok: false, status: next, json: async () => ({ error: { message: 'fail' } }) };
    }
    const [content, finishReason = 'stop'] = next;
    return {
      ok: true,
      status: 200,
      json: async () => ({ choices: [{ message: { content }, finish_reason: finishReason }] }),
    };
  };
}

beforeEach(() => {
  requests = [];
  Object.assign(config.ai, { baseUrl: 'http://ai.test/v1', apiKey: 'test-key', timeoutMs: 2000 });
});

afterEach(() => {
  globalThis.fetch = realFetch;
  Object.assign(config.ai, realAi);
});

const FULL = '**Các bước:**\n1. **Kiểm tra ý thức**: hỏi ông có nghe không.\n2. Nếu khó thở, ==gọi ngay 115==.';

test('isTruncated: câu trả lời đầy đủ không bị coi là cụt', () => {
  assert.strictEqual(aiService.isTruncated(FULL, 'stop'), false);
  // mục danh sách cuối không có dấu chấm vẫn là đầy đủ
  assert.strictEqual(aiService.isTruncated('Bạn nên:\n1. Gọi người thân\n2. Theo dõi nhịp thở', 'stop'), false);
  assert.strictEqual(aiService.isTruncated('Chào bạn', 'stop'), false);
});

test('isTruncated: bắt được các kiểu bị cắt đã gặp thật', () => {
  assert.strictEqual(aiService.isTruncated(FULL, 'length'), true);
  assert.strictEqual(aiService.isTruncated('**Bạn có thể làm theo các bước sau:**\n\n1. **Kiểm', 'stop'), true);
  assert.strictEqual(aiService.isTruncated('Nếu nặng hơn thì ==gọi ngay', 'stop'), true);
  assert.strictEqual(
    aiService.isTruncated('Theo dõi nhịp thở, tim và mức độ tỉnh táo cho đến khi có sự giúp đỡ. Nếu tình trạng ổn định', 'stop'),
    true,
  );
});

test('chat: trả lời đầy đủ ngay lần đầu thì chỉ gọi AI một lần', async () => {
  mockReplies([FULL]);
  const r = await aiService.chat([{ role: 'user', content: 'hi' }]);
  assert.deepStrictEqual(r, { reply: FULL, truncated: false });
  assert.strictEqual(requests.length, 1);
});

test('chat: bị cắt thì thử lại 1 lần với max_tokens lớn hơn, dùng bản đầy đủ', async () => {
  mockReplies(['1. **Kiểm', 'length'], [FULL]);
  const r = await aiService.chat([{ role: 'user', content: 'hi' }]);
  assert.deepStrictEqual(r, { reply: FULL, truncated: false });
  assert.strictEqual(requests.length, 2);
  assert.ok(requests[1].max_tokens > requests[0].max_tokens);
});

test('chat: thử lại vẫn cụt thì trả bản dài hơn, đánh dấu truncated', async () => {
  mockReplies(['1. **Kiểm', 'length'], ['1. **Kiểm tra ý thức**: hỏi ông có', 'length']);
  const r = await aiService.chat([{ role: 'user', content: 'hi' }]);
  assert.strictEqual(r.truncated, true);
  assert.strictEqual(r.reply, '1. **Kiểm tra ý thức**: hỏi ông có');
  assert.strictEqual(requests.length, 2);
});

test('chat: lần thử lại bị lỗi thì vẫn trả câu trả lời lần đầu', async () => {
  mockReplies(['1. **Kiểm', 'length'], 429);
  const r = await aiService.chat([{ role: 'user', content: 'hi' }]);
  assert.deepStrictEqual(r, { reply: '1. **Kiểm', truncated: true });
});

test('chat: lỗi ngay lần đầu giữ nguyên AppError cũ', async () => {
  mockReplies(429);
  await assert.rejects(aiService.chat([{ role: 'user', content: 'hi' }]), { statusCode: 429 });
});

test('makeTitle: gộp khoảng trắng, cắt ~60 ký tự ở ranh giới từ', () => {
  assert.strictEqual(makeTitle('  Ông tôi   bị ngã\nthì sao?  '), 'Ông tôi bị ngã thì sao?');
  const long = 'Ông tôi năm nay tám mươi tuổi bị ngã trong nhà tắm lúc nửa đêm, giờ phải làm sao cho đúng cách?';
  const t = makeTitle(long);
  assert.ok(t.length <= 61, t);
  assert.ok(t.endsWith('…'));
  assert.ok(long.startsWith(t.slice(0, -1)));
});
