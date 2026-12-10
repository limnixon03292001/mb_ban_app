enum PlanPeriod { monthly, annual }

/// One plan on the paywall, with prices already formatted by the store in the
/// parent's currency.
class PremiumPlan {
  const PremiumPlan({
    required this.id,
    required this.period,
    required this.price,
    required this.priceString,
    this.pricePerMonthString,
    this.freeTrialDays,
    this.handle,
    this.productId,
  });

  /// The RevenueCat package identifier.
  final String id;
  final PlanPeriod period;

  /// The price per period, as a number (for comparing plans).
  final double price;

  /// "₱1,290.00": the price per period, formatted.
  final String priceString;

  /// For the annual plan: the price per month, formatted.
  final String? pricePerMonthString;

  /// Days of free trial this parent can get, or null when no trial is offered
  /// (Google Play only offers it to people who haven't had one).
  final int? freeTrialDays;

  /// What the subscription service needs to buy it (a RevenueCat Package).
  final Object? handle;

  /// The store product, e.g. "premium:yearly": matches
  /// [PremiumStatus.productId] when this is the plan the account pays for.
  final String? productId;

  bool get hasFreeTrial => (freeTrialDays ?? 0) > 0;
}

/// How much cheaper [annual] is than twelve months of [monthly], in percent, or
/// null when it isn't cheaper.
int? annualSavingPercent(PremiumPlan monthly, PremiumPlan annual) {
  final yearOfMonthly = monthly.price * 12;
  if (yearOfMonthly <= 0 || annual.price >= yearOfMonthly) return null;
  return ((1 - annual.price / yearOfMonthly) * 100).floor();
}
