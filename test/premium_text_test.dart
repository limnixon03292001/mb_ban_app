import 'package:app_1_ban_app/core/formatting/duration_format.dart';
import 'package:app_1_ban_app/features/subscription/domain/premium_status.dart';
import 'package:app_1_ban_app/features/subscription/domain/premium_plan.dart';
import 'package:app_1_ban_app/features/subscription/presentation/paywall_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 10, 13, 28);

  PremiumStatus active(DateTime end, {bool trial = false, bool renew = true}) =>
      PremiumStatus(
        isActive: true,
        isTrial: trial,
        willRenew: renew,
        expiresAt: end,
      );

  test('a renewal within a day says when exactly', () {
    expect(
      describePremium(active(DateTime(2026, 12, 10, 14, 28)), now: now),
      'Renews today at 2:28 PM',
    );
    expect(
      describePremium(active(DateTime(2026, 12, 11, 9, 5)), now: now),
      'Renews tomorrow at 9:05 AM',
    );
  });

  test('further away it gives the date', () {
    expect(
      describePremium(active(DateTime(2027, 12, 10, 13, 28)), now: now),
      'Renews on 10 Dec 2027',
    );
    expect(
      describePremium(
        active(DateTime(2026, 12, 13), trial: true, renew: false),
        now: now,
      ),
      'Free trial ends on 13 Dec',
    );
  });

  test('times use a 12-hour clock', () {
    expect(formatClock(0), '12:00 AM');
    expect(formatClock(9 * 60 + 5), '9:05 AM');
    expect(formatClock(12 * 60), '12:00 PM');
    expect(formatClock(18 * 60 + 9), '6:09 PM');
    // The end of the day is midnight.
    expect(formatClock(24 * 60), '12:00 AM');
  });

  test('tells monthly and yearly apart from the product name', () {
    PlanPeriod? period(String id) =>
        PremiumStatus(isActive: true, productId: id).periodFromName;
    // RevenueCat Test Store and Google Play ("product:base plan") names.
    expect(period('yearly'), PlanPeriod.annual);
    expect(period('premium:annual'), PlanPeriod.annual);
    expect(period('Premium:Yearly'), PlanPeriod.annual);
    expect(period('monthly'), PlanPeriod.monthly);
    expect(period('premium:monthly'), PlanPeriod.monthly);
    expect(period('premium:p1'), isNull);
  });
}
