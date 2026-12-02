import 'dart:async';

import 'package:flutter/material.dart';
import '../../services/api/api_client.dart';
import '../../services/api/chat_api_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_icons.dart';
import '../../core/l10n/localization.dart';
import '../../ui/common/app_icon.dart';
import '../../ui/layout/sos_app_header.dart';
import '../../ui/layout/state_message.dart';

/// Màn "Lịch sử trò chuyện" của Trợ lý chăm sóc sức khỏe.
///
/// Mở từ AiChatScreen và trả kết quả qua `Navigator.pop`:
/// - id cuộc trò chuyện người dùng chạm vào → màn chat tải lại tin nhắn cũ để hỏi tiếp
/// - [ChatHistoryScreen.newChat] → bắt đầu cuộc trò chuyện mới
class ChatHistoryScreen extends StatefulWidget {
  /// Giá trị trả về khi bấm "Cuộc trò chuyện mới".
  static const int newChat = 0;

  /// Báo cho màn chat khi một cuộc trò chuyện bị xóa (để bỏ cuộc đang mở nếu chính nó bị xóa).
  final void Function(int conversationId)? onDeleted;

  const ChatHistoryScreen({super.key, this.onDeleted});

  @override
  State<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends State<ChatHistoryScreen> {
  final TextEditingController _search = TextEditingController();
  Timer? _debounce;

  List<ChatConversationSummary> _items = const [];
  bool _loading = true;
  String? _error;
  // Bỏ qua kết quả của lần tìm cũ về muộn hơn lần tìm mới
  int _requestSeq = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final seq = ++_requestSeq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await ChatApiService.instance.listConversations(
        query: _search.text,
      );
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _error = 'Không kết nối được máy chủ';
        _loading = false;
      });
    }
  }

  void _onSearchChanged(String _) {
    setState(() {}); // cập nhật nút xóa ô tìm kiếm
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _load);
  }

  void _clearSearch() {
    _search.clear();
    _debounce?.cancel();
    _load();
  }

  Future<bool> _confirmDelete(ChatConversationSummary c) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa cuộc trò chuyện?'),
        content: Text(
          '“${c.title}” sẽ bị xóa khỏi lịch sử trên mọi thiết bị. Không thể hoàn tác.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white
                  : AppColors.ink800,
            ),
            child: Text(Localization.translate('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (confirmed != true) return false;

    try {
      await ChatApiService.instance.deleteConversation(c.id);
      widget.onDeleted?.call(c.id);
      return true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is ApiException ? e.message : 'Không xóa được, bạn thử lại nhé',
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
      return false;
    }
  }

  void _removeLocally(ChatConversationSummary c) {
    setState(() => _items = _items.where((e) => e.id != c.id).toList());
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Đã xóa cuộc trò chuyện')));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.ink400 : AppColors.ink500;

    return Scaffold(
      backgroundColor: isDark ? null : AppColors.white,
      appBar: SosAppHeader(
        title: 'Lịch sử trò chuyện',
        actions: [
          // Dấu + đen như nút quay lại, thay cho nút xanh to
          IconButton(
            tooltip: 'Cuộc trò chuyện mới',
            icon: AppIcon(
              AppIcons.add,
              size: 18,
              color: isDark ? Colors.white : AppColors.ink800,
            ),
            onPressed: () => Navigator.pop(context, ChatHistoryScreen.newChat),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _search,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Tìm câu hỏi đã hỏi',
                isDense: true,
                filled: true,
                fillColor: isDark ? AppColors.ink800 : AppColors.ink100,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(
                    color: isDark ? AppColors.ink600 : AppColors.ink300,
                  ),
                ),
                prefixIcon: Padding(
                  padding: const EdgeInsets.all(12),
                  child: AppIcon(AppIcons.search, size: 15, color: muted),
                ),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 42,
                  minHeight: 42,
                ),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Xóa tìm kiếm',
                        icon: AppIcon(AppIcons.close, size: 14, color: muted),
                        onPressed: _clearSearch,
                      ),
              ),
            ),
          ),
          Expanded(child: _buildBody(isDark)),
        ],
      ),
    );
  }

  Widget _buildBody(bool isDark) {
    if (_loading && _items.isEmpty) {
      return Center(
        child: CircularProgressIndicator(
          color: isDark ? AppColors.ink300 : AppColors.ink600,
        ),
      );
    }

    if (_error != null) {
      return StateMessage(
        icon: AppIcons.message,
        title: 'Không tải được lịch sử',
        message: _error!,
        action: StateMessageButton(label: 'Thử lại', onPressed: _load),
      );
    }

    if (_items.isEmpty) {
      final searching = _search.text.trim().isNotEmpty;
      return StateMessage(
        icon: searching ? AppIcons.search : AppIcons.message,
        title: searching
            ? 'Không tìm thấy cuộc trò chuyện nào'
            : 'Chưa có cuộc trò chuyện nào',
        message: searching
            ? 'Thử tìm bằng từ khác nhé.'
            : 'Các câu bạn hỏi Trợ lý sẽ được lưu ở đây, xem lại được trên cả điện thoại và web.',
      );
    }

    final groups = _groupByDay(_items);
    final children = <Widget>[];
    for (final group in groups) {
      children.add(_SectionHeader(group.label));
      for (var i = 0; i < group.items.length; i++) {
        final c = group.items[i];
        children.add(
          Dismissible(
            key: ValueKey('chat-${c.id}'),
            direction: DismissDirection.endToStart,
            confirmDismiss: (_) => _confirmDelete(c),
            onDismissed: (_) => _removeLocally(c),
            background: Container(
              color: AppColors.danger,
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(AppIcons.delete, size: 16, color: AppColors.onDanger),
                  SizedBox(width: 8),
                  Text(
                    'Xóa',
                    style: TextStyle(
                      color: AppColors.onDanger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            child: _ConversationRow(
              conversation: c,
              showDivider: i < group.items.length - 1,
              onTap: () => Navigator.pop(context, c.id),
            ),
          ),
        );
      }
    }
    children.add(
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
        child: Text(
          'Vuốt sang trái để xóa',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            color: isDark ? AppColors.ink500 : AppColors.ink400,
          ),
        ),
      ),
    );

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: children,
      ),
    );
  }
}

class _DayGroup {
  final String label;
  final List<ChatConversationSummary> items;
  _DayGroup(this.label, this.items);
}

/// Chia nhóm Hôm nay / Hôm qua / Tuần trước / Cũ hơn theo lần hỏi gần nhất (danh sách đã sắp mới → cũ).
List<_DayGroup> _groupByDay(List<ChatConversationSummary> items) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  String labelOf(DateTime t) {
    final days = today.difference(DateTime(t.year, t.month, t.day)).inDays;
    if (days <= 0) return 'Hôm nay';
    if (days == 1) return 'Hôm qua';
    if (days < 7) return 'Tuần trước';
    return 'Cũ hơn';
  }

  final groups = <_DayGroup>[];
  for (final c in items) {
    final label = labelOf(c.updatedAt);
    if (groups.isEmpty || groups.last.label != label) {
      groups.add(_DayGroup(label, []));
    }
    groups.last.items.add(c);
  }
  return groups;
}

String _two(int n) => n.toString().padLeft(2, '0');

/// Giờ cho hôm nay/hôm qua, ngày/tháng cho các ngày khác
String _timeLabel(DateTime t) {
  final now = DateTime.now();
  final days = DateTime(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime(t.year, t.month, t.day)).inDays;
  if (days <= 1) return '${_two(t.hour)}:${_two(t.minute)}';
  if (t.year == now.year) return '${_two(t.day)}/${_two(t.month)}';
  return '${_two(t.day)}/${_two(t.month)}/${t.year}';
}

/// Bỏ ký hiệu markdown để xem trước gọn trên một hai dòng
String _plainPreview(String raw) {
  return raw
      .replaceAll(RegExp(r'\*\*|__|==|`'), '')
      .replaceAll(RegExp(r'^\s*#{1,6}\s+', multiLine: true), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

class _SectionHeader extends StatelessWidget {
  final String label;
  const _SectionHeader(this.label);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: isDark ? AppColors.ink400 : AppColors.ink500,
        ),
      ),
    );
  }
}

class _ConversationRow extends StatelessWidget {
  final ChatConversationSummary conversation;
  final bool showDivider;
  final VoidCallback onTap;

  const _ConversationRow({
    required this.conversation,
    required this.showDivider,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.ink400 : AppColors.ink500;
    final c = conversation;
    final preview = _plainPreview(c.preview);

    return Material(
      color: isDark ? scheme.surface : AppColors.white,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 20, 12),
          decoration: BoxDecoration(
            border: showDivider
                ? Border(
                    bottom: BorderSide(
                      color: isDark ? AppColors.ink700 : AppColors.ink100,
                    ),
                  )
                : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Chấm đỏ nhỏ = cuộc trò chuyện có cảnh báo ==...==; không có thì chừa chỗ để chữ thẳng hàng
              SizedBox(
                width: 16,
                height: 22,
                child: c.hasWarning
                    ? Center(
                        child: Semantics(
                          label: 'Có cảnh báo quan trọng',
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.dangerOnDark
                                  : AppColors.danger,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(
                          child: Text(
                            c.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : AppColors.ink900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          _timeLabel(c.updatedAt),
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                      ],
                    ),
                    if (preview.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        preview,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.4,
                          color: muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
