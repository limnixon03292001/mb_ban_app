import 'package:material_ui/material_ui.dart';

import '../../../core/ui/app_list_tile.dart';
import '../../../core/ui/app_tokens.dart';

/// "What your child sees": a preview of the screen on a blocked game. The real
/// one is drawn natively by the accessibility service (BlockOverlay.kt); keep
/// the two looking alike.
class ChildScreenPreview extends StatelessWidget {
  const ChildScreenPreview({super.key});

  // BlockOverlay.kt colours.
  static const _lock = Color(0xFFB4ECD0);
  static const _body = Color(0xFFE8E0F5);
  static const _quote = Color(0xFFCFC3E8);
  static const _quoteBar = Color(0xFF8FE0BA);
  static const _link = Color(0xFFD9C8FF);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('What your child sees')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.edge,
            AppSpace.xxs,
            AppSpace.edge,
            AppSpace.edge,
          ),
          children: [
            Text(
              'When your child opens a blocked game, it closes and this '
              'appears. The quote changes each time.',
              style: AppText.lead,
            ),
            const SizedBox(height: AppSpace.xs),
            Text(
              'While Strict mode and Usage access are on, you can tap '
              '“I’m a parent: enter PIN” to let the game open for 15 minutes, '
              '30 minutes or 1 hour. Usage access is what closes it again on '
              'time.',
              style: AppText.body.copyWith(color: AppColors.body),
            ),
            const SizedBox(height: AppSpace.lg),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: _mockScreen(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mockScreen() {
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 40, 24, 16),
        decoration: BoxDecoration(
          color: AppColors.plum,
          borderRadius: BorderRadius.circular(32),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The game's own icon (here a stand-in) with a lock badge.
            SizedBox(
              width: 80,
              height: 80,
              child: Stack(
                children: [
                  const AppIcon(label: 'Roblox', size: 68),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: _lock,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.plum, width: 3),
                      ),
                      child: const Icon(
                        Icons.lock_outline_rounded,
                        size: 16,
                        color: AppColors.plum,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.md),
            Text(
              'Roblox is closed for now.',
              style: AppText.title.copyWith(color: Colors.white, height: 1.1),
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              'A parent has set this game to stay closed on this phone. If you '
              'think it should be open, ask them.',
              style: AppText.body.copyWith(color: _body, fontSize: 15),
            ),
            const SizedBox(height: AppSpace.md),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 3,
                    decoration: BoxDecoration(
                      color: _quoteBar,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '“Taking a break is a power move.”',
                      style: AppText.body.copyWith(color: _quote, fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),
            Container(
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                'Go to home screen',
                style: AppText.label.copyWith(color: AppColors.plum),
              ),
            ),
            const SizedBox(height: AppSpace.xs),
            Container(
              height: 44,
              alignment: Alignment.center,
              child: Text(
                'I’m a parent: enter PIN',
                style: AppText.labelSmall.copyWith(color: _link),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
