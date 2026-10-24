import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../services/chat_api_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_icons.dart';
import '../widgets/app_icon.dart';
import '../widgets/chat_markdown.dart';
import '../widgets/mascot_float.dart';
import '../widgets/sos_app_header.dart';
import 'chat_history_screen.dart';

/// Màn chat với trợ lý AI. App chỉ gọi backend `/api/chat`;
/// API key và nhà cung cấp AI nằm ở backend (.env), không có trong app.
/// Mỗi cuộc trò chuyện được lưu trên server theo tài khoản, xem lại ở màn Lịch sử trò chuyện.
class AiChatScreen extends StatefulWidget {
  /// Mở lại một cuộc trò chuyện đã lưu; null = cuộc trò chuyện mới.
  final int? conversationId;

  const AiChatScreen({super.key, this.conversationId});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _ChatMessage {
  final String role; // 'user' hoặc 'assistant'
  final String content;
  final bool isError;

  /// Câu trả lời bị cắt ngang, server không lưu vào lịch sử
  final bool truncated;
  const _ChatMessage(this.role, this.content, {this.isError = false, this.truncated = false});
}

// Gợi ý ở màn trống, chạm là gửi luôn
const _suggestions = [
  'Người già bị ngã thì sơ cứu thế nào?',
  'Thiết bị SOS báo pin yếu phải làm sao?',
  'Chỉ số huyết áp bao nhiêu là bình thường?',
];

/// 3 câu gợi ý gom trong một khung trắng, mỗi câu một dòng có mũi tên xám
class _SuggestionList extends StatelessWidget {
  final ValueChanged<String> onPick;
  const _SuggestionList({required this.onPick});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final line = isDark ? AppColors.ink700 : AppColors.ink100;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isDark ? AppColors.ink700 : AppColors.ink200),
      ),
      child: Column(
        children: [
          for (var i = 0; i < _suggestions.length; i++)
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onPick(_suggestions[i]),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    border: i < _suggestions.length - 1 ? Border(bottom: BorderSide(color: line)) : null,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _suggestions[i],
                          style: TextStyle(fontSize: 14.5, color: isDark ? Colors.white : AppColors.ink800),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const AppIcon(AppIcons.chevronRight, size: 12, color: AppColors.ink400),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AiChatScreenState extends State<AiChatScreen> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final List<_ChatMessage> _messages = [];
  bool _sending = false;

  /// Cuộc trò chuyện đang mở trên server; null cho tới khi câu hỏi đầu được trả lời và lưu
  int? _conversationId;
  bool _loadingConversation = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    if (widget.conversationId != null) {
      _openConversation(widget.conversationId!);
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _openConversation(int id) async {
    setState(() {
      _conversationId = id;
      _messages.clear();
      _loadingConversation = true;
      _loadError = null;
    });
    try {
      final messages = await ChatApiService.instance.getMessages(id);
      if (!mounted || _conversationId != id) return;
      setState(() {
        _messages.addAll(messages.map((m) => _ChatMessage(m.role, m.content)));
        _loadingConversation = false;
      });
      _scrollToEnd(animate: false);
    } catch (e) {
      if (!mounted || _conversationId != id) return;
      setState(() {
        _loadError = e is ApiException ? e.message : 'Không kết nối được máy chủ';
        _loadingConversation = false;
      });
    }
  }

  void _startNewChat() {
    setState(() {
      _conversationId = null;
      _messages.clear();
      _loadError = null;
      _loadingConversation = false;
    });
    _input.clear();
  }

  Future<void> _openHistory() async {
    final result = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => ChatHistoryScreen(
          // Cuộc đang mở bị xóa ở màn Lịch sử thì quay về màn chat trống
          onDeleted: (id) {
            if (mounted && id == _conversationId) _startNewChat();
          },
        ),
      ),
    );
    if (!mounted || result == null) return;
    if (result == ChatHistoryScreen.newChat) {
      _startNewChat();
    } else if (result != _conversationId || _loadError != null) {
      _openConversation(result);
    }
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _sending || _loadingConversation) return;

    final conversationId = _conversationId;
    setState(() {
      _messages.add(_ChatMessage('user', text));
      _sending = true;
    });
    _input.clear();
    _scrollToEnd();

    try {
      // Server tự lấy các câu trước của cuộc trò chuyện làm ngữ cảnh, app không gửi history
      final r = await ChatApiService.instance.ask(text, conversationId: conversationId);
      if (!mounted) return;
      setState(() {
        _conversationId = r.conversationId ?? _conversationId;
        _messages.add(_ChatMessage('assistant', r.reply, truncated: r.truncated));
      });
    } on ApiException catch (e) {
      if (e.statusCode == 404 && conversationId != null) {
        // Cuộc trò chuyện đã bị xóa ở thiết bị khác: câu hỏi kế tiếp sẽ mở cuộc mới
        _conversationId = null;
        _showError('Cuộc trò chuyện này đã bị xóa trên thiết bị khác, câu tiếp theo sẽ bắt đầu cuộc trò chuyện mới');
      } else {
        _showError(e.message);
      }
    } catch (_) {
      _showError('Không kết nối được máy chủ');
    } finally {
      if (mounted) setState(() => _sending = false);
      _scrollToEnd();
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() => _messages.add(_ChatMessage('assistant', '$message. Bạn thử gửi lại nhé.', isError: true)));
  }

  void _scrollToEnd({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (animate) {
        _scroll.animateTo(end, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      } else {
        _scroll.jumpTo(end);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Icon trên header cùng màu đen với nút quay lại; không bấm được thì xám
    final iconColor = isDark ? Colors.white : AppColors.ink800;
    final disabledIconColor = isDark ? AppColors.ink600 : AppColors.ink300;
    final busy = _sending || _loadingConversation;
    final canStartNew = !busy && (_messages.isNotEmpty || _conversationId != null);

    return Scaffold(
      appBar: SosAppHeader(
        title: 'Trợ lý chăm sóc sức khỏe',
        actions: [
          IconButton(
            tooltip: 'Cuộc trò chuyện mới',
            icon: AppIcon(AppIcons.add, size: 18, color: canStartNew ? iconColor : disabledIconColor),
            onPressed: canStartNew ? _startNewChat : null,
          ),
          IconButton(
            tooltip: 'Lịch sử trò chuyện',
            icon: AppIcon(AppIcons.alerts, size: 18, color: _sending ? disabledIconColor : iconColor),
            onPressed: _sending ? null : _openHistory,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: _buildMessages(scheme)),
          if (_sending)
            Padding(
              padding: const EdgeInsets.only(left: 12, bottom: 8),
              child: Row(
                children: [
                  const MascotFloat(asset: 'assets/mascot/mascot_head.png', height: 26, amplitude: 3, shadow: false, period: Duration(milliseconds: 900)),
                  const SizedBox(width: 8),
                  Text('Đang trả lời...', style: TextStyle(color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Nhập câu hỏi...',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.send),
                    color: iconColor,
                    disabledColor: disabledIconColor,
                    onPressed: busy ? null : _send,
                    tooltip: 'Gửi',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessages(ColorScheme scheme) {
    if (_loadingConversation) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/mascot/mascot_worry.png', height: 110),
              const SizedBox(height: 12),
              const Text('Không mở được cuộc trò chuyện', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text(_loadError!, textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => _openConversation(_conversationId!),
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    }

    if (_messages.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const MascotFloat(asset: 'assets/mascot/mascot_wave.png', height: 200),
              const SizedBox(height: 12),
              const Text(
                'Chào bạn, mình là trợ lý SOS Care!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                'Hỏi mình về sơ cứu, cách dùng thiết bị SOS hoặc ứng dụng.',
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              _SuggestionList(onPick: _send),
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: _openHistory,
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).brightness == Brightness.dark ? AppColors.ink300 : AppColors.ink600,
                  minimumSize: const Size(0, 44),
                ),
                icon: const AppIcon(AppIcons.alerts, size: 14),
                label: const Text('Xem lại các cuộc trò chuyện trước'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.all(12),
      itemCount: _messages.length,
      itemBuilder: (context, i) {
        final m = _messages[i];
        final isUser = m.role == 'user';
        final isReply = !isUser && !m.isError;
        final bubble = Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: isReply
              ? const EdgeInsets.fromLTRB(14, 12, 14, 14)
              : const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          constraints: BoxConstraints(
            // Câu trả lời của AI thường dài, có danh sách: cho rộng hơn để ít xuống dòng
            maxWidth: MediaQuery.of(context).size.width * (isReply ? 0.86 : 0.8),
          ),
          decoration: BoxDecoration(
            color: isUser
                ? scheme.primary
                : (m.isError ? scheme.errorContainer : scheme.surface),
            border: isReply ? Border.all(color: scheme.outlineVariant) : null,
            borderRadius: isReply
                ? const BorderRadius.only(
                    topLeft: Radius.circular(14),
                    topRight: Radius.circular(14),
                    bottomRight: Radius.circular(14),
                    bottomLeft: Radius.circular(4),
                  )
                : BorderRadius.circular(10),
          ),
          child: isReply
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ChatMarkdown(m.content, style: TextStyle(color: scheme.onSurface)),
                    if (m.truncated) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Câu trả lời có thể chưa đầy đủ và chưa được lưu vào lịch sử. Bạn hỏi lại nhé.',
                        style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ],
                )
              : Text(
                  m.content,
                  style: TextStyle(
                    color: isUser ? scheme.onPrimary : scheme.onErrorContainer,
                    height: 1.35,
                  ),
                ),
        );
        if (isUser) {
          return Align(alignment: Alignment.centerRight, child: bubble);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Image.asset(m.isError ? 'assets/mascot/mascot_worry.png' : 'assets/mascot/mascot_head.png', width: m.isError ? 44 : 32),
            const SizedBox(width: 6),
            Flexible(child: bubble),
          ],
        );
      },
    );
  }
}
