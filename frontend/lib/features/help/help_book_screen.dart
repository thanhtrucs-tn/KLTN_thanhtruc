import 'package:flutter/material.dart';
import '../../core/l10n/localization.dart';
import '../../core/state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_icons.dart';
import '../../ui/common/app_icon.dart';
import '../../ui/layout/soft_background.dart';
import 'help_content.dart';
import 'help_illustration.dart';
import 'help_storage.dart';

/// Sách lật của một chủ đề: mỗi trang một hình minh họa, một tiêu đề, vài câu giải thích.
/// Lật tới "Xong" thì đánh dấu chủ đề là đã xem và trả về true cho mục lục.
class HelpBookScreen extends StatefulWidget {
  const HelpBookScreen({
    super.key,
    required this.topic,
    required this.chapterKey,
  });

  final HelpTopic topic;
  final String chapterKey;

  @override
  State<HelpBookScreen> createState() => _HelpBookScreenState();
}

class _HelpBookScreenState extends State<HelpBookScreen> {
  final PageController _controller = PageController();
  int _page = 0;

  int get _count => widget.topic.pages.length;
  bool get _isLast => _page == _count - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Duration _duration(BuildContext context) =>
      MediaQuery.of(context).disableAnimations
      ? Duration.zero
      : const Duration(milliseconds: 280);

  void _go(int delta) {
    final target = _page + delta;
    if (target < 0 || target >= _count) return;
    _controller.animateToPage(
      target,
      duration: _duration(context),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _next() async {
    if (!_isLast) return _go(1);
    final navigator = Navigator.of(context);
    await HelpStorage.markRead(AppState().currentAccountId, widget.topic.id);
    if (navigator.mounted) navigator.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.white : AppColors.softInk;
    final muted = isDark ? AppColors.ink300 : AppColors.softInkMuted;
    final royal = isDark ? AppColors.primary : AppColors.royal;
    final t = Localization.translate;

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
                      tooltip: t('helpClose'),
                      onPressed: () => Navigator.of(context).pop(false),
                      icon: AppIcon(AppIcons.close, size: 20, color: ink),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                t('helpPageOf')
                                    .replaceAll('{i}', '${_page + 1}')
                                    .replaceAll('{n}', '$_count'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: ink,
                                ),
                              ),
                              Text(
                                t(widget.chapterKey),
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          LinearProgressIndicator(
                            value: (_page + 1) / _count,
                            minHeight: 4,
                            backgroundColor: isDark
                                ? AppColors.ink700
                                : AppColors.softLine,
                            color: royal,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _count,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (context, i) {
                    final page = widget.topic.pages[i];
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          HelpIllustration(page.ill),
                          const SizedBox(height: 18),
                          Text(
                            t(widget.topic.pageTitleKey(i)),
                            style: TextStyle(
                              fontSize: 18,
                              height: 1.3,
                              fontWeight: FontWeight.w700,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            t(widget.topic.pageBodyKey(i)),
                            style: TextStyle(
                              fontSize: 14.5,
                              height: 1.55,
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 16, 14),
                child: Row(
                  children: [
                    SizedBox(
                      width: 96,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: _page == 0 ? null : () => _go(-1),
                          child: Text(t('tourBack')),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < _count; i++)
                            AnimatedContainer(
                              duration: _duration(context),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: i == _page ? 18 : 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: i == _page
                                    ? royal
                                    : (isDark
                                          ? AppColors.ink600
                                          : AppColors.ink300),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 120,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: ElevatedButton(
                          onPressed: _next,
                          child: Text(t(_isLast ? 'helpDone' : 'tourNext')),
                        ),
                      ),
                    ),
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
