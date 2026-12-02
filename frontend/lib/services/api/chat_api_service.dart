import 'api_client.dart';

/// Một dòng trên màn Lịch sử trò chuyện (GET /api/chat/conversations).
class ChatConversationSummary {
  final int id;
  final String title;

  /// Câu trả lời cuối của AI (còn nguyên ký hiệu `**`, `==`; màn hình tự bỏ đi).
  final String preview;

  /// AI từng dùng cụm `==...==` cảnh báo trong cuộc này → chấm đỏ đầu dòng.
  final bool hasWarning;
  final int messageCount;
  final DateTime updatedAt;

  const ChatConversationSummary({
    required this.id,
    required this.title,
    required this.preview,
    required this.hasWarning,
    required this.messageCount,
    required this.updatedAt,
  });

  factory ChatConversationSummary.fromJson(Map<String, dynamic> json) {
    return ChatConversationSummary(
      id: (json['id'] as num).toInt(),
      title: json['title']?.toString() ?? '',
      preview: json['preview']?.toString() ?? '',
      hasWarning: json['hasWarning'] == true,
      messageCount: (json['messageCount'] as num?)?.toInt() ?? 0,
      updatedAt:
          DateTime.tryParse(json['updatedAt']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
    );
  }
}

/// Một tin nhắn đã lưu của cuộc trò chuyện.
class ChatHistoryMessage {
  final String role; // 'user' hoặc 'assistant'
  final String content;
  const ChatHistoryMessage(this.role, this.content);
}

/// Kết quả của POST /api/chat.
class ChatReply {
  final String reply;

  /// Null khi câu trả lời bị cắt ngang ở câu hỏi đầu (server không lưu bản thiếu).
  final int? conversationId;

  /// AI trả lời cụt cả sau khi server đã thử lại: vẫn hiện nhưng không được lưu vào lịch sử.
  final bool truncated;

  const ChatReply(this.reply, this.conversationId, this.truncated);
}

/// Gọi các endpoint /api/chat: hỏi trợ lý AI và lịch sử trò chuyện (lưu theo tài khoản trên server).
class ChatApiService {
  ChatApiService._();
  static final ChatApiService instance = ChatApiService._();

  /// Hỏi AI. Không truyền [conversationId] thì server tạo cuộc trò chuyện mới;
  /// ngữ cảnh các câu trước do server tự lấy từ DB, app không gửi history nữa.
  Future<ChatReply> ask(String message, {int? conversationId}) async {
    final data = await ApiClient.instance.post(
      '/api/chat',
      body: {'message': message, 'conversationId': ?conversationId},
    );
    final map = data is Map ? data : const {};
    return ChatReply(
      map['reply']?.toString() ?? '',
      (map['conversationId'] as num?)?.toInt(),
      map['truncated'] == true,
    );
  }

  /// Danh sách cuộc trò chuyện, mới hỏi gần nhất trước. [query] tìm trong tiêu đề và nội dung.
  Future<List<ChatConversationSummary>> listConversations({
    String? query,
  }) async {
    final q = query?.trim() ?? '';
    final data = await ApiClient.instance.get(
      '/api/chat/conversations',
      query: {'limit': '100', if (q.isNotEmpty) 'q': q},
    );
    final list = (data as List?) ?? const [];
    return list
        .map((e) => ChatConversationSummary.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Toàn bộ tin nhắn của một cuộc trò chuyện, cũ trước mới sau.
  Future<List<ChatHistoryMessage>> getMessages(int conversationId) async {
    final data = await ApiClient.instance.get(
      '/api/chat/conversations/$conversationId',
    );
    final messages =
        (data is Map ? data['messages'] as List? : null) ?? const [];
    return messages
        .map(
          (e) => ChatHistoryMessage(
            e['role']?.toString() ?? 'assistant',
            e['content']?.toString() ?? '',
          ),
        )
        .toList();
  }

  Future<void> deleteConversation(int conversationId) async {
    await ApiClient.instance.delete('/api/chat/conversations/$conversationId');
  }
}
