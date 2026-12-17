import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../../core/l10n/localization.dart';
import '../../relatives/widgets/add_relative_dialog.dart';
import '../../../ui/cards/soft_card.dart';
import '../../onboarding/tour_keys.dart';

/// Hiện khi tài khoản chưa có người thân nào.
class EmptyRelativesCard extends StatelessWidget {
  const EmptyRelativesCard({super.key, required this.ink, required this.muted});
  final Color ink;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 0),
      child: SoftCard(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(
              Localization.translate('noRelatives'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              Localization.translate('noRelativesHint'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: muted),
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: TourKeys.addRelative,
              onPressed: () => AddRelativeDialog.show(context),
              style: FilledButton.styleFrom(backgroundColor: AppColors.royal),
              child: Text(Localization.translate('addFirstRelative')),
            ),
          ],
        ),
      ),
    );
  }
}
