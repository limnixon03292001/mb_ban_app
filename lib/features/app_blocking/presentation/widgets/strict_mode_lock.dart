import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/app_tokens.dart';
import '../../../../core/ui/cards.dart';

/// Around a control that Strict mode switches off (it's already disabled):
/// tapping it says why, instead of nothing happening.
class StrictModeLock extends StatelessWidget {
  const StrictModeLock({super.key, required this.locked, required this.child});

  final bool locked;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!locked) return child;
    // A disabled button doesn't take the tap, so this gets it.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showStrictModeToast(context),
      child: child,
    );
  }
}

/// "Strict mode is on" on Home and Games: the same deep green as the Parent PIN
/// card, so it's clear at a glance why things can't be changed.
class StrictModeBanner extends StatelessWidget {
  const StrictModeBanner({super.key, required this.text});

  /// What is locked on this screen, and how to unlock it.
  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: AppColors.mintInk,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(Icons.lock, color: AppColors.mint, size: 20),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Strict mode is on',
                    style: AppText.labelSmall.copyWith(
                      color: AppColors.surface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    text,
                    style: AppText.small.copyWith(
                      fontSize: 14,
                      color: AppColors.mint,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void showStrictModeToast(BuildContext context) => showChangeToast(
  context,
  'Strict mode is on. To change this, unlock it in Settings › Parent PIN.',
  icon: Icons.lock_outline,
);
