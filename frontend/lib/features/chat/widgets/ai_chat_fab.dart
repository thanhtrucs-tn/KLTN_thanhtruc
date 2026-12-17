import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/l10n/localization.dart';

/// Mascot robot nguyên thân đang cầm khung chat, nổi ở góc dưới bên phải và bồng bềnh nhẹ
/// (lên xuống, nghiêng vài độ) như đang lơ lửng. Bấm để mở trợ lý AI từ bất kỳ tab nào,
/// kể cả khi chưa thêm người thân. Ảnh vẽ từ file nguồn `docs/mascot_source/mascot_chat.svg`.
/// Đặt vào `Scaffold.floatingActionButton` để tự nằm phía trên thanh điều hướng dưới.
/// Tôn trọng cài đặt "giảm chuyển động": bật thì mascot đứng yên.
class AiChatFab extends StatefulWidget {
  const AiChatFab({super.key});

  @override
  State<AiChatFab> createState() => _AiChatFabState();
}

class _AiChatFabState extends State<AiChatFab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _float.stop();
    } else if (!_float.isAnimating) {
      _float.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = Localization.translate('qaChat').replaceAll('\n', ' ');
    final image = Image.asset(
      'assets/mascot/mascot_chat.png',
      height: 88,
      excludeFromSemantics: true,
    );
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.pushNamed(context, '/chat'),
          child: AnimatedBuilder(
            animation: _float,
            child: image,
            builder: (context, child) {
              final t = Curves.easeInOut.transform(_float.value);
              return Transform.translate(
                offset: Offset(0, -7 * t),
                child: Transform.rotate(
                  angle: (t - 0.5) * 2 * 1.5 * math.pi / 180,
                  alignment: Alignment.bottomCenter,
                  child: child,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
