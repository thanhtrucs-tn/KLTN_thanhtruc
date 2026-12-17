import 'package:flutter/material.dart';
import '../../core/l10n/localization.dart';
import '../help/help_screen.dart';
import '../../services/api/api_client.dart';
import '../../services/api/chat_api_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_icons.dart';
import '../../ui/common/app_icon.dart';
import 'widgets/chat_markdown.dart';
import '../../ui/mascot/lively_mascot.dart';
import '../../ui/common/motion.dart';
import '../../ui/layout/soft_background.dart';
import '../../ui/cards/soft_card.dart';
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
  const _ChatMessage(
    this.role,
    this.content, {
    this.isError = false,
    this.truncated = false,
  });
}

// Gợi ý ở màn trống, chạm là gửi luôn
const _suggestions = [
  'Người già bị ngã thì sơ cứu thế nào?',
  'Thiết bị SOS báo pin yếu phải làm sao?',
  'Chỉ số huyết áp bao nhiêu là bình thường?',
];

/// Các câu gợi ý dạng viên thuốc xếp dọc, chạm là gửi luôn. Viên cuối là lối tắt mở Sổ tay
/// hướng dẫn (không gửi cho AI, vì AI không biết giao diện app): có mũi tên để phân biệt.
class _SuggestionList extends StatelessWidget {
  final ValueChanged<String> onPick;
  final VoidCallback onOpenGuide;
  const _SuggestionList({required this.onPick, required this.onOpenGuide});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.primary : AppColors.royal;

    Widget pill(int i, String text, VoidCallback onTap, {bool arrow = false}) {
      return FadeSlideIn(
        delay: Duration(milliseconds: 90 * i),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: isDark ? AppColors.ink800 : AppColors.white,
            shape: StadiumBorder(
              side: BorderSide(
                color: isDark ? AppColors.ink600 : AppColors.royalSoft,
                width: 1.5,
              ),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        text,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                    ),
                    if (arrow) ...[
                      const SizedBox(width: 8),
                      AppIcon(AppIcons.chevronRight, size: 12, color: accent),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < _suggestions.length; i++)
          pill(i, _suggestions[i], () => onPick(_suggestions[i])),
        pill(
          _suggestions.length,
          Localization.translate('chatSuggestGuide'),
          onOpenGuide,
          arrow: true,
        ),
      ],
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
        _loadError = e is ApiException
            ? e.message
            : 'Không kết nối được máy chủ';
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
      final r = await ChatApiService.instance.ask(
        text,
        conversationId: conversationId,
      );
      if (!mounted) return;
      setState(() {
        _conversationId = r.conversationId ?? _conversationId;
        _messages.add(
          _ChatMessage('assistant', r.reply, truncated: r.truncated),
        );
      });
    } on ApiException catch (e) {
      if (e.statusCode == 404 && conversationId != null) {
        // Cuộc trò chuyện đã bị xóa ở thiết bị khác: câu hỏi kế tiếp sẽ mở cuộc mới
        _conversationId = null;
        _showError(
          'Cuộc trò chuyện này đã bị xóa trên thiết bị khác, câu tiếp theo sẽ bắt đầu cuộc trò chuyện mới',
        );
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
    setState(
      () => _messages.add(
        _ChatMessage(
          'assistant',
          '$message. Bạn thử gửi lại nhé.',
          isError: true,
        ),
      ),
    );
  }

  void _scrollToEnd({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (animate) {
        _scroll.animateTo(
          end,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      } else {
        _scroll.jumpTo(end);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final busy = _sending || _loadingConversation;
    final canStartNew =
        !busy && (_messages.isNotEmpty || _conversationId != null);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SoftBackground(
        child: SafeArea(
          child: Column(
            children: [
              _header(isDark, canStartNew),
              Expanded(child: _buildMessages(isDark)),
              if (_sending)
                const Padding(
                  padding: EdgeInsets.only(left: 20, bottom: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: MascotTyping(label: 'Đang trả lời'),
                  ),
                ),
              _composer(isDark, busy),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(bool isDark, bool canStartNew) {
    final ink = isDark ? AppColors.white : AppColors.ink900;
    final off = isDark ? AppColors.ink600 : AppColors.ink300;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: AppIcon(AppIcons.back, size: 20, color: ink),
            onPressed: () => Navigator.maybePop(context),
          ),
          Expanded(
            child: Text(
              'Chat AI hỗ trợ',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Cuộc trò chuyện mới',
            icon: AppIcon(
              AppIcons.add,
              size: 18,
              color: canStartNew ? ink : off,
            ),
            onPressed: canStartNew ? _startNewChat : null,
          ),
          IconButton(
            tooltip: 'Lịch sử trò chuyện',
            icon: AppIcon(
              AppIcons.alerts,
              size: 18,
              color: _sending ? off : ink,
            ),
            onPressed: _sending ? null : _openHistory,
          ),
        ],
      ),
    );
  }

  /// Ô nhập dạng viên thuốc và nút gửi tròn xanh.
  Widget _composer(bool isDark, bool busy) {
    final accent = isDark ? AppColors.primary : AppColors.royal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
      child: Row(
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: isDark ? AppColors.ink800 : AppColors.white,
                borderRadius: BorderRadius.circular(99),
                boxShadow: isDark
                    ? null
                    : const [
                        BoxShadow(
                          color: AppColors.softShadow,
                          blurRadius: 14,
                          offset: Offset(0, 3),
                        ),
                      ],
              ),
              child: TextField(
                controller: _input,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: const InputDecoration(
                  hintText: 'Nhập câu hỏi của bạn...',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Semantics(
            button: true,
            label: 'Gửi',
            child: GestureDetector(
              onTap: busy ? null : _send,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: busy
                      ? (isDark ? AppColors.ink700 : AppColors.ink200)
                      : accent,
                ),
                child: Center(
                  child: AppIcon(
                    AppIcons.send,
                    size: 20,
                    color: busy ? AppColors.ink400 : AppColors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessages(bool isDark) {
    final ink = isDark ? AppColors.white : AppColors.ink900;
    final muted = isDark ? AppColors.ink300 : AppColors.ink700;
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
              Text(
                'Không mở được cuộc trò chuyện',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _loadError!,
                textAlign: TextAlign.center,
                style: TextStyle(color: muted),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => _openConversation(_conversationId!),
                style: FilledButton.styleFrom(backgroundColor: AppColors.royal),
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
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(child: LivelyMascot(height: 170)),
              const SizedBox(height: 4),
              FadeSlideIn(
                child: SoftCard(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Chào bạn, mình là trợ lý SOS Care!',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Hỏi mình về sơ cứu, cách dùng thiết bị SOS hoặc ứng dụng.',
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _SuggestionList(
                onPick: _send,
                onOpenGuide: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HelpScreen()),
                ),
              ),
              Center(
                child: TextButton.icon(
                  onPressed: _openHistory,
                  style: TextButton.styleFrom(
                    foregroundColor: muted,
                    minimumSize: const Size(0, 44),
                  ),
                  icon: const AppIcon(AppIcons.alerts, size: 14),
                  label: const Text('Xem lại các cuộc trò chuyện trước'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      itemCount: _messages.length,
      itemBuilder: (context, i) {
        final m = _messages[i];
        final isUser = m.role == 'user';
        final isReply = !isUser && !m.isError;
        final accent = isDark ? AppColors.primary : AppColors.royal;
        final maxW =
            MediaQuery.of(context).size.width * (isReply ? 0.78 : 0.78);

        if (isUser) {
          return Align(
            alignment: Alignment.centerRight,
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 5),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              constraints: BoxConstraints(maxWidth: maxW),
              decoration: BoxDecoration(
                color: accent,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(4),
                ),
              ),
              child: Text(
                m.content,
                style: TextStyle(
                  color: isDark ? AppColors.onPrimary : AppColors.white,
                  height: 1.35,
                  fontSize: 14.5,
                ),
              ),
            ),
          );
        }

        final avatar = Image.asset(
          m.isError
              ? 'assets/mascot/mascot_worry.png'
              : 'assets/mascot/mascot_head.png',
          width: m.isError ? 44 : 34,
        );
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Tin nhắn mới nhất: mascot nảy lên khi xuất hiện.
              i == _messages.length - 1 ? PopIn(child: avatar) : avatar,
              const SizedBox(width: 8),
              Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxW),
                  child: SoftCard(
                    radius: 18,
                    color: m.isError
                        ? (isDark
                              ? AppColors.dangerNight
                              : AppColors.dangerSoft.withValues(alpha: 0.6))
                        : null,
                    padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
                    child: isReply
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ChatMarkdown(
                                m.content,
                                style: TextStyle(
                                  color: isDark
                                      ? AppColors.white
                                      : AppColors.ink900,
                                ),
                              ),
                              if (m.truncated) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Câu trả lời có thể chưa đầy đủ và chưa được lưu vào lịch sử. Bạn hỏi lại nhé.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontStyle: FontStyle.italic,
                                    color: isDark
                                        ? AppColors.ink300
                                        : AppColors.ink700,
                                  ),
                                ),
                              ],
                            ],
                          )
                        : Text(
                            m.content,
                            style: TextStyle(
                              color: isDark
                                  ? AppColors.dangerOnDark
                                  : AppColors.dangerDeep,
                              height: 1.35,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
