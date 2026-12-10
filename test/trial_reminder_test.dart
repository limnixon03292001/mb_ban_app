import 'package:app_1_ban_app/features/subscription/domain/premium_status.dart';
import 'package:app_1_ban_app/features/subscription/domain/trial_reminder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 10, 13, 0);
  final end = DateTime(2026, 12, 13, 13, 30);

  PremiumStatus trial({bool renews = true}) => PremiumStatus(
    isActive: true,
    isTrial: true,
    willRenew: renews,
    expiresAt: end,
  );

  test('a day before a trial ends, with the time it ends', () {
    final reminder = trialReminderFor(trial(), now: now)!;
    expect(reminder.at, DateTime(2026, 12, 12, 13, 30));
    expect(reminder.title, 'Your free trial ends tomorrow');
    expect(reminder.text, contains('At 1:30 PM tomorrow Premium starts'));
    expect(reminder.text, contains('Cancel in Google Play before then.'));
  });

  test('the app\'s own trial says nothing is charged', () {
    final reminder = trialReminderFor(trial(renews: false), now: now)!;
    expect(reminder.title, 'Your free trial ends tomorrow');
    expect(
      reminder.text,
      'Premium ends at 1:30 PM tomorrow. To keep it, choose a plan in the '
      'app. Nothing is charged automatically.',
    );
  });

  test('no reminder without a trial, or with less than a day left', () {
    expect(trialReminderFor(PremiumStatus.free, now: now), isNull);
    expect(
      trialReminderFor(
        PremiumStatus(isActive: true, willRenew: true, expiresAt: end),
        now: now,
      ),
      isNull,
    );
    expect(
      trialReminderFor(trial(), now: DateTime(2026, 12, 12, 14, 0)),
      isNull,
    );
  });
}
