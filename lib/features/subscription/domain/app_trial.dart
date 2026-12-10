import 'package:flutter/foundation.dart';

import '../../../core/config/app_keys.dart';

/// How long the app's free trial lasts: no payment method, nothing charged
/// when it ends.
const appTrialDays = 3;

/// [appTrialDays], or the debug-only TRIAL_MINUTES from keys.json for testing.
Duration get appTrialLength => kDebugMode && AppKeys.trialMinutes > 0
    ? const Duration(minutes: AppKeys.trialMinutes)
    : const Duration(days: appTrialDays);
