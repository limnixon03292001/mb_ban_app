import '../../../core/formatting/duration_format.dart';
import 'premium_status.dart';

/// The notification a day before a free trial ends.
class TrialReminderPlan {
  const TrialReminderPlan({
    required this.at,
    required this.title,
    required this.text,
  });

  final DateTime at;
  final String title;
  final String text;
}

/// How long before the end of a trial the reminder comes.
const trialReminderLead = Duration(days: 1);

/// The reminder for [status], or null when there is none to give: no trial, or
/// less than a day of it left (e.g. short test trials).
TrialReminderPlan? trialReminderFor(PremiumStatus status, {DateTime? now}) {
  final end = status.expiresAt;
  if (!status.isActive || !status.isTrial || end == null) return null;
  final at = end.subtract(trialReminderLead);
  if (!at.isAfter(now ?? DateTime.now())) return null;
  final time = formatTimeOf(end);
  return status.willRenew
      // A store trial that turns into a paid plan by itself.
      ? TrialReminderPlan(
          at: at,
          title: 'Your free trial ends tomorrow',
          text:
              'At $time tomorrow Premium starts and Google Play charges you. '
              'Not for you? Cancel in Google Play before then.',
        )
      // The app's own trial: nothing is charged.
      : TrialReminderPlan(
          at: at,
          title: 'Your free trial ends tomorrow',
          text:
              'Premium ends at $time tomorrow. To keep it, choose a plan in '
              'the app. Nothing is charged automatically.',
        );
}
