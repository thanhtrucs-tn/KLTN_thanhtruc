import 'package:flutter/material.dart';
import '../../core/l10n/localization.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_icons.dart';
import '../../ui/common/app_icon.dart';
import 'help_content.dart';

/// Vẽ hình minh họa của một trang sách bằng chính các thành phần giống app thật
/// (nút, chip trạng thái, thanh tab...), để người dùng nhận ra khi gặp ngoài đời.
class HelpIllustration extends StatelessWidget {
  const HelpIllustration(this.ill, {super.key});

  final HelpIll ill;

  static String _t(String key) =>
      Localization.translate(key).replaceAll('\n', ' ');

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 220,
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.ink800 : AppColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: isDark
            ? null
            : const [
                BoxShadow(
                  color: AppColors.softShadow,
                  blurRadius: 16,
                  offset: Offset(0, 4),
                ),
              ],
      ),
      child: Center(child: _body(context, isDark)),
    );
  }

  Widget _body(BuildContext context, bool isDark) {
    switch (ill.kind) {
      case HelpIllKind.button:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Pulse(child: _button(_t(ill.keys.first), ill.style, isDark)),
            const SizedBox(height: 14),
            Text(
              _t('help_ill_hereOnScreen'),
              style: TextStyle(fontSize: 12.5, color: _muted(isDark)),
            ),
          ],
        );
      case HelpIllKind.form:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < ill.keys.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: _field(_t(ill.keys[i]), ill.values[i], isDark),
              ),
          ],
        );
      case HelpIllKind.chips:
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < ill.keys.length; i++)
              _chip(_t(ill.keys[i]), ill.tones[i]),
          ],
        );
      case HelpIllKind.tiles:
        return Row(
          children: [
            for (var i = 0; i < ill.keys.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: _tile(ill.values[i], _t(ill.keys[i]), isDark)),
            ],
          ],
        );
      case HelpIllKind.qr:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Pulse(
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.ink900 : AppColors.softInk,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Center(
                  child: AppIcon(AppIcons.qr, size: 88, color: AppColors.white),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _t('help_ill_qrUnderBox'),
              style: TextStyle(fontSize: 12.5, color: _muted(isDark)),
            ),
          ],
        );
      case HelpIllKind.tabs:
        return _tabs(isDark);
      case HelpIllKind.rows:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < ill.keys.length; i++)
              _row(_t(ill.keys[i]), ill.tones[i], isDark),
          ],
        );
      case HelpIllKind.alert:
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.dangerSoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _t('help_ill_rowSos'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.dangerDeep,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: AppColors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: AppIcon(
                        AppIcons.close,
                        size: 16,
                        color: AppColors.softInk,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: _Pulse(
                      child: _button(
                        _t('confirmAlert'),
                        HelpButtonStyle.danger,
                        isDark,
                        compact: true,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      case HelpIllKind.confirmDialog:
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? AppColors.ink900 : AppColors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark ? AppColors.ink700 : AppColors.softLine,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _t('help_ill_sosConfirmTitle'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: _ink(isDark),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _button(
                    _t('cancel'),
                    HelpButtonStyle.ghost,
                    isDark,
                    compact: true,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: _Pulse(
                      child: _button(
                        _t('help_ill_sendSos'),
                        HelpButtonStyle.danger,
                        isDark,
                        compact: true,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      case HelpIllKind.hint:
        return _chip(_t(ill.keys.first), HelpTone.red, big: true);
    }
  }

  static Color _ink(bool isDark) =>
      isDark ? AppColors.white : AppColors.softInk;
  static Color _muted(bool isDark) =>
      isDark ? AppColors.ink300 : AppColors.softInkMuted;
  static Color _royal(bool isDark) =>
      isDark ? AppColors.primary : AppColors.royal;

  static Widget _button(
    String label,
    HelpButtonStyle style,
    bool isDark, {
    bool compact = false,
  }) {
    final filled = style != HelpButtonStyle.ghost;
    final bg = style == HelpButtonStyle.danger
        ? AppColors.danger
        : (isDark ? AppColors.primary : AppColors.royal);
    final fg = !filled
        ? _royal(isDark)
        : (style == HelpButtonStyle.danger
              ? AppColors.onDanger
              : (isDark ? AppColors.onPrimary : AppColors.white));
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 14 : 22,
        vertical: compact ? 10 : 12,
      ),
      decoration: BoxDecoration(
        color: filled ? bg : null,
        border: filled ? null : Border.all(color: _royal(isDark)),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: compact ? 13 : 14,
          fontWeight: FontWeight.w500,
          color: fg,
        ),
      ),
    );
  }

  static Widget _field(String label, String value, bool isDark) {
    return Container(
      width: 240,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: Border.all(color: isDark ? AppColors.ink600 : AppColors.ink300),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: _muted(isDark))),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: _ink(isDark),
            ),
          ),
        ],
      ),
    );
  }

  static (Color bg, Color fg) _tone(HelpTone t) {
    switch (t) {
      case HelpTone.ok:
        return (AppColors.successSoft, AppColors.okDeep);
      case HelpTone.amber:
        return (AppColors.amberSoft, AppColors.amberDeep);
      case HelpTone.red:
        return (AppColors.dangerSoft, AppColors.dangerDeep);
      case HelpTone.gray:
        return (AppColors.ink100, AppColors.ink600);
    }
  }

  static Widget _chip(String label, HelpTone tone, {bool big = false}) {
    final (bg, fg) = _tone(tone);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: big ? 18 : 12,
        vertical: big ? 10 : 6,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: big ? 15 : 13,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  static Widget _tile(String value, String caption, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        border: Border.all(
          color: isDark ? AppColors.ink600 : AppColors.softLine,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: _ink(isDark),
            ),
          ),
          const SizedBox(height: 2),
          Text(caption, style: TextStyle(fontSize: 11, color: _muted(isDark))),
        ],
      ),
    );
  }

  static Widget _row(String label, HelpTone tone, bool isDark) {
    final (_, fg) = _tone(tone);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 13.5, color: _ink(isDark)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabs(bool isDark) {
    const icons = [
      AppIcons.home,
      AppIcons.mapTab,
      AppIcons.healthTab,
      AppIcons.alerts,
      AppIcons.settings,
    ];
    const labels = ['home', 'tabMap', 'tabHealth', 'alerts', 'settings'];
    return Row(
      children: [
        for (var i = 0; i < icons.length; i++)
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: i == ill.tab
                    ? (isDark ? AppColors.ink700 : AppColors.royalSoft)
                    : null,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(
                    icons[i],
                    size: 18,
                    color: i == ill.tab ? _royal(isDark) : _muted(isDark),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _t(labels[i]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: i == ill.tab
                          ? FontWeight.w700
                          : FontWeight.w400,
                      color: i == ill.tab ? _royal(isDark) : _muted(isDark),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Nhịp phồng nhẹ để chỉ ra phần cần để ý. Tôn trọng cài đặt "giảm chuyển động".
class _Pulse extends StatefulWidget {
  const _Pulse({required this.child});
  final Widget child;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.of(context).disableAnimations;
    if (reduce) {
      _c.stop();
      _started = false;
    } else if (!_started) {
      _c.repeat(reverse: true);
      _started = true;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: Tween(
        begin: 1.0,
        end: 1.05,
      ).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
      child: widget.child,
    );
  }
}
