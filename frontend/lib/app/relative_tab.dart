import 'package:flutter/material.dart';
import '../core/models/elderly_model.dart';
import '../theme/app_icons.dart';
import '../core/state/app_state.dart';
import '../core/l10n/localization.dart';
import '../features/relatives/widgets/relative_picker.dart';
import '../ui/layout/state_message.dart';
import '../features/health/steps_screen.dart';
import '../features/map/map_view_screen.dart';

/// Khung dùng chung cho tab "Bản đồ" và "Sức khỏe": hai màn này vốn làm việc với
/// MỘT người thân, nên tab hiển thị người thân đang chọn ([AppState.selectedRelative]),
/// đổi qua hàng ảnh [RelativePicker]. Chưa có người thân thì báo trạng thái trống.
class _RelativeTab extends StatelessWidget {
  final Widget Function(ElderlyModel elderly) builder;
  const _RelativeTab({required this.builder});

  @override
  Widget build(BuildContext context) {
    final state = AppState();
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final selected = state.selectedRelative;
        if (selected == null) {
          return Scaffold(
            body: SafeArea(
              child: StateMessage(
                icon: AppIcons.heart,
                title: Localization.translate('noRelatives'),
                message: Localization.translate('noRelativesHint'),
              ),
            ),
          );
        }
        // Key theo id để đổi người thân thì màn con dựng lại từ đầu.
        return KeyedSubtree(
          key: ValueKey(selected.id),
          child: builder(selected),
        );
      },
    );
  }
}

/// Tab Sức khỏe của MainShell.
class HealthTab extends StatelessWidget {
  const HealthTab({super.key});

  @override
  Widget build(BuildContext context) =>
      _RelativeTab(builder: (e) => StepsScreen(elderly: e));
}

/// Tab Bản đồ của MainShell.
class MapTab extends StatelessWidget {
  const MapTab({super.key});

  @override
  Widget build(BuildContext context) => _RelativeTab(
    builder: (e) => MapViewScreen(
      elderly: e,
      embedded: true,
      topExtra: const RelativePicker(onMap: true),
    ),
  );
}
