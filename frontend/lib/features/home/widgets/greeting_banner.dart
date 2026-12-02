import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../../core/state/app_state.dart';
import '../../../core/l10n/localization.dart';
import '../../../ui/mascot/lively_mascot.dart';

/// Khung xin chào có mascot robot nhô lên trên mép.
class GreetingBanner extends StatelessWidget {
  const GreetingBanner({
    super.key,
    required this.state,
    required this.ink,
    required this.muted,
    required this.isDark,
  });
  final AppState state;
  final Color ink;
  final Color muted;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final name = state.userProfile.name.trim();
    // Chừa phía trên 36px để mascot nhô ra khỏi khung banner.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 38, 16, 0),
      child: SizedBox(
        height: 96,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.ink800
                      : AppColors.royalSoft.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 140, 0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.isEmpty
                            ? Localization.translate('homeGreetingNoName')
                            : Localization.translate(
                                'homeGreeting',
                              ).replaceAll('{name}', name),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        Localization.translate('homeGreetingSub'),
                        maxLines: 2,
                        style: TextStyle(fontSize: 12.5, color: muted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Mascot to hơn khung và nhô lên trên mép banner; chuyển động, chạm vào thì nhảy và thả tim.
            const Positioned(
              right: 6,
              bottom: -8,
              child: LivelyMascot(height: 124, glow: false),
            ),
          ],
        ),
      ),
    );
  }
}
