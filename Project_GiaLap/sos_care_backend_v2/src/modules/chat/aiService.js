const config = require('../../config/config');
const AppError = require('../../utils/AppError');

// Gọi chatbot AI theo chuẩn OpenAI-compatible: POST {baseUrl}/chat/completions.
// Groq, OpenAI, OpenRouter, Ollama... đều nhận cùng định dạng này,
// nên file này không phụ thuộc nhà cung cấp nào (xem config.ai).

const MAX_TOKENS = 900;
// Lần thử lại cho thêm chỗ, phòng khi lần đầu bị cắt vì hết max_tokens
const RETRY_MAX_TOKENS = 1500;

// Gọi AI một lần. Trả về { reply, finishReason }.
async function requestOnce(messages, maxTokens) {
  const { baseUrl, apiKey, model, timeoutMs } = config.ai;

  // Provider chạy local như Ollama không cần key; các nhà cung cấp trên mạng thì cần
  if (!apiKey && !/localhost|127\.0\.0\.1/.test(baseUrl)) {
    throw new AppError('Server chưa cấu hình AI_API_KEY', 503);
  }

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);

  let response;
  try {
    response = await fetch(`${baseUrl.replace(/\/+$/, '')}/chat/completions`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        ...(apiKey ? { Authorization: `Bearer ${apiKey}` } : {}),
      },
      body: JSON.stringify({ model, messages, temperature: 0.4, max_tokens: maxTokens }),
      signal: controller.signal,
    });
  } catch (err) {
    if (err.name === 'AbortError') {
      throw new AppError('AI trả lời quá lâu, bạn thử lại nhé', 504);
    }
    console.error('Không kết nối được dịch vụ AI:', err.message);
    throw new AppError('Không kết nối được dịch vụ AI', 502);
  } finally {
    clearTimeout(timer);
  }

  const body = await response.json().catch(() => null);

  if (!response.ok) {
    // Chỉ ghi log chi tiết ở server, không đưa message của nhà cung cấp (có thể chứa thông tin key) về app
    console.error('Dịch vụ AI trả lỗi', response.status, body && body.error && body.error.message);
    if (response.status === 429) {
      throw new AppError('AI đang quá tải, bạn thử lại sau ít phút', 429);
    }
    throw new AppError('Dịch vụ AI đang gặp lỗi', 502);
  }

  const choice = body && body.choices && body.choices[0];
  const reply = choice && choice.message && choice.message.content;
  if (!reply || !reply.trim()) {
    throw new AppError('AI không trả về nội dung', 502);
  }
  return { reply: reply.trim(), finishReason: choice.finish_reason || null };
}

// Câu trả lời bị cắt ngang giữa chừng?
// - finish_reason = 'length': nhà cung cấp báo hết max_tokens
// - còn dấu ** hoặc ==...== chưa đóng (đã gặp thật: "1. **Kiểm")
// - kết thúc lưng chừng ở một chữ, không có dấu câu (đã gặp thật: "... Nếu tình trạng ổn định")
//   chỉ xét khi câu cuối là câu văn dài, để không bắt nhầm mục danh sách ngắn không có dấu chấm.
function isTruncated(reply, finishReason) {
  if (finishReason === 'length') return true;
  if ((reply.match(/\*\*/g) || []).length % 2 !== 0) return true;
  if ((reply.match(/==/g) || []).length % 2 !== 0) return true;

  const lastLine = reply.split('\n').pop().trim();
  const isListItem = /^(\d{1,2}[.)]|[-*•+])\s/.test(lastLine);
  const endsMidSentence = /[\p{L}\p{N}]$/u.test(lastLine);
  return endsMidSentence && !isListItem && lastLine.split(/\s+/).length >= 8;
}

// messages = [{ role: 'system' | 'user' | 'assistant', content: '...' }, ...]
// Trả về { reply, truncated }. Bị cắt ngang thì hỏi lại thêm 1 lần;
// lần hai vẫn cụt thì trả về bản dài hơn với truncated = true để controller không lưu câu trả lời thiếu.
async function chat(messages) {
  const first = await requestOnce(messages, MAX_TOKENS);
  if (!isTruncated(first.reply, first.finishReason)) {
    return { reply: first.reply, truncated: false };
  }

  console.warn('AI trả lời bị cắt ngang (finish_reason=%s), thử lại 1 lần', first.finishReason);
  let second;
  try {
    second = await requestOnce(messages, RETRY_MAX_TOKENS);
  } catch (_) {
    // Lần thử lại lỗi (quá tải, timeout...): vẫn còn câu trả lời lần đầu để đưa cho người dùng
    return { reply: first.reply, truncated: true };
  }
  if (!isTruncated(second.reply, second.finishReason)) {
    return { reply: second.reply, truncated: false };
  }

  const longer = second.reply.length >= first.reply.length ? second : first;
  return { reply: longer.reply, truncated: true };
}

module.exports = { chat, isTruncated };
