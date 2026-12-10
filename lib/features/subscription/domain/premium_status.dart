import 'premium_plan.dart';

/// Apps that can be blocked without Premium. Same limit as the native
/// BlockingConfigStore.FREE_BLOCKED_APP_LIMIT, which enforces it.
const freeBlockedAppLimit = 2;

/// Whether this phone has Premium, and in which state, as RevenueCat reports it.
class PremiumStatus {
  const PremiumStatus({
    required this.isActive,
    this.isTrial = false,
    this.willRenew = false,
    this.hasBillingIssue = false,
    this.expiresAt,
    this.productId,
    this.managementUrl,
  });

  static const free = PremiumStatus(isActive: false);

  final bool isActive;

  /// In the free trial (still Premium).
  final bool isTrial;

  /// False after cancelling: Premium continues until [expiresAt], then ends.
  final bool willRenew;

  /// The last payment failed; Google Play is retrying (grace period). Still
  /// Premium, but the parent should update their payment method.
  final bool hasBillingIssue;

  /// When the current period (or trial) ends.
  final DateTime? expiresAt;

  /// The store product, e.g. "premium:annual".
  final String? productId;

  /// Where the parent manages or cancels the subscription (Google Play).
  final String? managementUrl;

  /// Monthly or yearly, guessed from the product name ("premium:annual",
  /// "yearly", "monthly"…); null when the name doesn't say. Prefer
  /// PremiumController.paidPeriod, which checks the store's plans first.
  PlanPeriod? get periodFromName {
    final id = productId?.toLowerCase();
    if (id == null) return null;
    if (id.contains('annual') || id.contains('year')) return PlanPeriod.annual;
    if (id.contains('month')) return PlanPeriod.monthly;
    return null;
  }
}
