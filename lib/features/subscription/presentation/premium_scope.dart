import 'package:material_ui/material_ui.dart';

import '../domain/premium_status.dart';
import 'paywall_screen.dart';
import 'premium_controller.dart';

/// Makes the [PremiumController] available to every screen, so a Premium check
/// doesn't have to be passed through each constructor.
class PremiumScope extends InheritedNotifier<PremiumController> {
  const PremiumScope({
    super.key,
    required PremiumController controller,
    required super.child,
  }) : super(notifier: controller);

  /// Rebuilds the caller when Premium or the account changes.
  static PremiumController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PremiumScope>()!.notifier!;

  /// For event handlers: no rebuilds.
  static PremiumController read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PremiumScope>()!.notifier!;
}

/// Before blocking [adding] more apps on top of [blockedCount]: within the free
/// limit, or with Premium (after the paywall, if needed).
Future<bool> canBlockMore(
  BuildContext context, {
  required int blockedCount,
  int adding = 1,
}) async {
  if (blockedCount + adding <= freeBlockedAppLimit) return true;
  return requirePremium(context, PaywallReason.moreApps);
}

/// Before a Premium-only action: true straight away with Premium; otherwise
/// shows the paywall and returns whether Premium is active afterwards.
Future<bool> requirePremium(BuildContext context, PaywallReason reason) async {
  final premium = PremiumScope.read(context);
  if (premium.isPremium) return true;
  await showPaywall(context, reason);
  return premium.isPremium;
}
