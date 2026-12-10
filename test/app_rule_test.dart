import 'package:app_1_ban_app/features/schedules/domain/app_rule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppRule.summary', () {
    test('describes common schedules', () {
      expect(AppRule.alwaysBlocked.summary, 'Always blocked');
      expect(
        AppRule.defaultAllowed.summary,
        'Allowed every day · max 1 h a day',
      );
      expect(
        const AppRule(
          allowedDays: {6, 7},
          startMinute: 10 * 60,
          endMinute: 18 * 60 + 30,
        ).summary,
        'Allowed weekends, 10:00 AM–6:30 PM',
      );
      expect(
        const AppRule(allowedDays: {3, 1}, dailyLimits: {1: 90, 3: 90}).summary,
        'Allowed Mon, Wed · max 1 h 30 min a day',
      );
      expect(
        const AppRule(
          allowedDays: {1, 3, 6},
          dailyLimits: {1: 30, 3: 30},
        ).summary,
        'Allowed Mon, Wed, Sat · max 30 min Mon, Wed; no limit Sat',
      );
    });
  });

  group('AppRule.sentenceFor', () {
    test('says each kind of rule in plain words', () {
      expect(
        AppRule.alwaysBlocked.sentenceFor('Roblox'),
        'Roblox stays closed.',
      );
      expect(
        const AppRule(
          allowedDays: {1, 2, 3, 4, 5},
          startMinute: 15 * 60,
          endMinute: 18 * 60,
        ).sentenceFor('Roblox'),
        'Roblox can be played on Mon–Fri, between 3:00 PM and 6:00 PM.',
      );
      expect(
        AppRule.defaultAllowed.sentenceFor('Roblox'),
        'Roblox can be played for up to 1 h a day, at any time.',
      );
      expect(
        const AppRule(
          allowedDays: {1, 2, 3, 4, 5, 6, 7},
          startMinute: 15 * 60,
          endMinute: 18 * 60,
          dailyLimits: {1: 60, 2: 60, 3: 60, 4: 60, 5: 60, 6: 60, 7: 60},
        ).sentenceFor('Roblox'),
        'Roblox can be played every day between 3:00 PM and 6:00 PM, for up to '
        '1 h a day.',
      );
    });

    test('names different limits per day', () {
      expect(
        const AppRule(
          allowedDays: {1, 3, 6},
          dailyLimits: {1: 30, 3: 30},
        ).sentenceFor('Roblox'),
        'Roblox can be played on Mon, Wed, Sat, for up to 30 min on '
        'Mon, Wed and no limit on Sat.',
      );
    });
  });

  test('the end time must be after the start time', () {
    const rule = AppRule(allowedDays: {1}, startMinute: 600, endMinute: 600);
    expect(rule.validationError, isNotNull);
    expect(AppRule.defaultAllowed.validationError, isNull);
  });

  test('survives the method channel round trip', () {
    const rule = AppRule(
      allowedDays: {5, 1},
      startMinute: 900,
      endMinute: 1080,
      // A limit for Tuesday, which isn't allowed, is dropped.
      dailyLimits: {1: 45, 2: 30, 5: 120},
    );
    final copy = AppRule.fromMap(rule.toMap());
    expect(copy.toMap(), {
      'allowedDays': [1, 5],
      'startMinute': 900,
      'endMinute': 1080,
      'dailyLimits': {1: 45, 5: 120},
    });
  });
}
