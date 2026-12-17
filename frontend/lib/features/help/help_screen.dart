import 'package:flutter/material.dart';
import '../../core/l10n/localization.dart';
import '../../core/state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_icons.dart';
import '../../ui/cards/soft_card.dart';
import '../../ui/common/app_icon.dart';
import '../../ui/layout/soft_background.dart';
import '../onboarding/tour_controller.dart';
import 'help_book_screen.dart';
import 'help_content.dart';
import 'help_storage.dart';

/// Sổ tay hướng dẫn: mục lục theo chương, có ô tìm kiếm và nhãn "Đã xem".
/// Mở từ Cài đặt, nhóm Trợ giúp.
class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  final TextEditingController _search = TextEditingController();
  Set<String> _read = {};
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadRead();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadRead() async {
    final ids = await HelpStorage.readIds(AppState().currentAccountId);
    if (mounted) setState(() => _read = ids);
  }

  Future<void> _open(HelpTopic topic, String chapterKey) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => HelpBookScreen(topic: topic, chapterKey: chapterKey),
      ),
    );
    if (mounted) _loadRead();
  }

  /// Đóng sổ tay rồi chạy tour: tour vẽ trên khung chính nên phải quay về khung đó trước.
  void _runTour() {
    Navigator.of(context).pop();
    TourController.instance.start();
  }

  bool _matches(HelpChapter c, HelpTopic t) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final tr = Localization.translate;
    final hay = '${tr(t.titleKey)} ${tr(t.descKey)} ${tr(c.titleKey)}'
        .toLowerCase();
    return hay.contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.white : AppColors.softInk;
    final muted = isDark ? AppColors.ink300 : AppColors.softInkMuted;
    final royal = isDark ? AppColors.primary : AppColors.royal;
    final t = Localization.translate;

    final shown = [
      for (final c in HelpContent.chapters)
        (
          c,
          [
            for (final topic in c.topics)
              if (_matches(c, topic)) topic,
          ],
        ),
    ].where((e) => e.$2.isNotEmpty).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SoftBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 20, 0),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: t('tourBack'),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: AppIcon(AppIcons.back, size: 20, color: ink),
                    ),
                    Text(
                      t('helpTitle'),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    TextField(
                      controller: _search,
                      onChanged: (v) => setState(() => _query = v),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: t('helpSearchHint'),
                        prefixIcon: Padding(
                          padding: const EdgeInsets.all(14),
                          child: AppIcon(
                            AppIcons.search,
                            size: 16,
                            color: muted,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SoftCard(
                      color: isDark ? AppColors.ink800 : AppColors.royalSoft,
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t('helpRerunTitle'),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  t('helpRerunBody'),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.4,
                                    color: muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton(
                            onPressed: _runTour,
                            child: Text(t('tourStart')),
                          ),
                        ],
                      ),
                    ),
                    if (shown.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 32,
                          horizontal: 16,
                        ),
                        child: Text(
                          t('helpNoResult').replaceAll('{q}', _query.trim()),
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13.5, color: muted),
                        ),
                      ),
                    for (final (chapter, topics) in shown) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(6, 20, 6, 8),
                        child: Text(
                          t(chapter.titleKey).toUpperCase(),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: muted,
                          ),
                        ),
                      ),
                      SoftCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (var i = 0; i < topics.length; i++) ...[
                              if (i > 0) const Divider(height: 1),
                              _TopicRow(
                                topic: topics[i],
                                isRead: _read.contains(topics[i].id),
                                ink: ink,
                                muted: muted,
                                royal: royal,
                                onTap: () => _open(topics[i], chapter.titleKey),
                              ),
                            ],
                          ],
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

class _TopicRow extends StatelessWidget {
  const _TopicRow({
    required this.topic,
    required this.isRead,
    required this.ink,
    required this.muted,
    required this.royal,
    required this.onTap,
  });

  final HelpTopic topic;
  final bool isRead;
  final Color ink;
  final Color muted;
  final Color royal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final t = Localization.translate;
    return ListTile(
      minVerticalPadding: 12,
      title: Text(
        t(topic.titleKey),
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: ink),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          t(topic.descKey),
          style: TextStyle(fontSize: 12.5, color: muted),
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            t(isRead ? 'helpRead' : 'helpUnread'),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: isRead
                  ? (isDark ? AppColors.success : AppColors.okDeep)
                  : royal,
            ),
          ),
          const SizedBox(width: 8),
          AppIcon(AppIcons.chevronRight, size: 14, color: muted),
        ],
      ),
      onTap: onTap,
    );
  }
}
