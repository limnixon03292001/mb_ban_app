import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/platform/native_bridge.dart';
import '../../account/data/auth_service.dart';
import '../data/subscription_service.dart';
import '../data/trial_service.dart';
import '../domain/app_trial.dart';
import '../domain/premium_plan.dart';
import '../domain/premium_status.dart';
import '../domain/trial_reminder.dart';

/// Premium, the free trial and the parent's account, for the whole app.
///
/// Premium is either **paid** (a subscription in RevenueCat) or the app's own
/// **free trial**: a few days, no payment method, nothing charged at the end,
/// once per account email (recorded in Firestore). Both belong to the
/// signed-in parent, so they work on every phone they sign in on. The free
/// version needs no account.
///
/// The blocking service gets both: whether a paid subscription is active and
/// when the trial ends, so it ends the trial by itself, even offline.
class PremiumController extends ChangeNotifier {
  PremiumController({
    required this._subscriptions,
    required this._auth,
    required this._trials,
    required this._bridge,
    this._unlockWithoutKeys = false,
  });

  final SubscriptionService _subscriptions;
  final AuthService _auth;
  final TrialService _trials;
  final NativeBridge _bridge;

  /// Debug builds made without a RevenueCat key unlock everything, so
  /// developing other features isn't blocked by the paywall. Never in release.
  final bool _unlockWithoutKeys;

  /// Everything is unlocked only because this debug build has no RevenueCat key.
  bool get isDeveloperUnlock =>
      _unlockWithoutKeys && !_subscriptions.isConfigured;

  /// The paid subscription, as RevenueCat reports it.
  PremiumStatus _paid = PremiumStatus.free;

  /// When this account started its free trial; null if never (or unknown).
  DateTime? _trialStartedAt;

  /// What the app shows and enforces: paid Premium, the free trial, or Free.
  PremiumStatus get status {
    if (_paid.isActive) return _paid;
    final end = trialEndsAt;
    if (end != null && end.isAfter(DateTime.now())) {
      return PremiumStatus(isActive: true, isTrial: true, expiresAt: end);
    }
    return _paid;
  }

  bool get isPremium => status.isActive;

  /// A paid subscription (not the free trial), e.g. one to cancel in Google Play.
  bool get hasPaidPremium => _paid.isActive;

  /// Monthly or yearly: the plan this account pays for. Matched against the
  /// store's plans first, then guessed from the product name; null when
  /// there's no paid plan or it can't be told.
  PlanPeriod? get paidPeriod {
    if (!_paid.isActive) return null;
    final id = _paid.productId;
    for (final plan in _plans ?? const <PremiumPlan>[]) {
      if (plan.productId != null && plan.productId == id) return plan.period;
    }
    return _paid.periodFromName;
  }

  /// When the free trial ends (or ended); null if it was never started.
  DateTime? get trialEndsAt => _trialStartedAt?.add(appTrialLength);

  /// This account has had its free trial (it may still be running).
  bool get trialUsed => _trialStartedAt != null;

  /// The paywall can offer the free trial: it's set up, and as far as we know
  /// this parent hasn't had it. (Signed out, we only find out after sign-in.)
  bool get canStartTrial =>
      _trials.isConfigured &&
      _auth.isConfigured &&
      !_paid.isActive &&
      !trialUsed;

  /// Signed in, confirmed or not.
  AppUser? _account;

  /// The parent's account, once its email is confirmed. Premium, the trial and
  /// the parent PIN only use a confirmed account.
  AppUser? get user => _account?.emailConfirmed == true ? _account : null;
  bool get isSignedIn => user != null;

  /// Signed in, but the email isn't confirmed yet.
  AppUser? get unconfirmedAccount =>
      _account?.emailConfirmed == false ? _account : null;

  List<PremiumPlan>? _plans;

  /// Null until loaded with [loadPlans].
  List<PremiumPlan>? get plans => _plans;

  /// Built with a RevenueCat key, so Premium can be bought.
  bool get canBuy => _subscriptions.isConfigured;

  /// Built with Firebase keys, so parents can have an account.
  bool get canSignIn => _auth.isConfigured;

  bool _busy = false;
  bool get isBusy => _busy;

  String? _error;
  String? get error => _error;

  /// The account form field [error] is about (email, password), if any.
  AuthField? _errorField;
  AuthField? get errorField => _errorField;

  Future<void>? _starting;

  /// Signs the last parent back in and loads Premium. Safe to call repeatedly.
  Future<void> start() => _starting ??= _start();

  Future<void> _start() async {
    try {
      _account = await _auth.start();
    } on Exception catch (e) {
      debugPrint('Sign-in could not start: $e');
    }
    await _loadTrial();
    try {
      await _subscriptions.start(userId: user?.id);
      _subscriptions.onStatusChanged = _apply;
      if (_subscriptions.isConfigured) {
        _paid = await _subscriptions.getStatus();
      } else if (isDeveloperUnlock) {
        _paid = const PremiumStatus(isActive: true, willRenew: true);
      }
    } on SubscriptionException catch (e) {
      _error = e.message;
    }
    _sync();
  }

  /// When the app comes back to the front: a renewal, cancellation or expiry
  /// may have happened meanwhile, or the trial may have ended.
  Future<void> refresh() async {
    await start();
    if (_subscriptions.isConfigured) {
      // Past the end of the period: the saved copy is out of date.
      final end = _paid.expiresAt;
      final ended = end != null && !end.isAfter(DateTime.now());
      try {
        _paid = await _subscriptions.getStatus(fresh: ended);
      } on SubscriptionException {
        // Offline: keep the last known status (RevenueCat caches it too).
      }
    }
    _sync();
  }

  Future<void> loadPlans() => _run(() async {
    await start();
    _plans = await _subscriptions.getPlans();
  });

  /// A new account. Its email must be confirmed ([checkEmailConfirmed])
  /// before it counts. False when it failed ([error] says why).
  Future<bool> createAccount(String email, String password) => _runOk(() async {
    await start();
    _account = await _auth.createAccount(email, password);
    if (isSignedIn) await _useAccount();
  });

  /// Signs in and links Premium and the trial to the account (once its email
  /// is confirmed). False when it failed ([error] says why).
  Future<bool> signIn(String email, String password) => _runOk(() async {
    await start();
    _account = await _auth.signIn(email, password);
    if (isSignedIn) await _useAccount();
  });

  /// After the parent opened the link: true when the email is now confirmed.
  Future<bool> checkEmailConfirmed() async {
    await _run(() async {
      _account = await _auth.reload();
      if (isSignedIn) await _useAccount();
    });
    return isSignedIn;
  }

  Future<bool> resendEmailConfirmation() => _runOk(_auth.sendEmailConfirmation);

  Future<bool> sendPasswordReset(String email) =>
      _runOk(() => _auth.sendPasswordReset(email));

  /// Premium and the trial now belong to the confirmed account.
  Future<void> _useAccount() async {
    await _loadTrial();
    _paid = await _subscriptions.logIn(user!.id);
    _sync();
  }

  /// Starts the free trial (the parent must be signed in). True when Premium
  /// is active afterwards. Needs the internet; [error] says why when it fails.
  Future<bool> startTrial() async {
    if (!isSignedIn) return false;
    if (isPremium) return true; // Already Premium (or trial) on this account.
    await _run(() async {
      if (trialUsed) {
        throw const TrialException(
          'You’ve already had your free trial. Choose a plan to keep Premium.',
        );
      }
      _trialStartedAt = await _trials.start(user!);
      _sync();
    });
    return isPremium;
  }

  /// A forgotten parent PIN: the account password proves it's the parent.
  /// False when it's wrong or offline ([error] says why).
  Future<bool> confirmPassword(String password) =>
      _runOk(() => _auth.confirmPassword(password));

  /// Premium stays with the account, so this phone goes back to Free.
  Future<void> signOut() => _run(() async {
    // An unconfirmed account never reached RevenueCat.
    final hadAccount = isSignedIn;
    await _auth.signOut();
    _account = null;
    _trialStartedAt = null;
    if (hadAccount) _paid = await _subscriptions.logOut();
    _sync();
  });

  /// Firebase asks for the [password] again before deleting.
  Future<bool> deleteAccount(String password) => _runOk(() async {
    final hadAccount = isSignedIn;
    await _auth.deleteAccount(password);
    _account = null;
    _trialStartedAt = null;
    if (hadAccount) _paid = await _subscriptions.logOut();
    _sync();
  });

  /// True when Premium is active afterwards. False when cancelled or failed.
  Future<bool> purchase(PremiumPlan plan) async {
    await _run(() async {
      final status = await _subscriptions.purchase(plan);
      if (status != null) _apply(status);
    });
    return isPremium;
  }

  /// True when a **paid** subscription was found. The free trial doesn't
  /// count: it isn't a purchase, so there's nothing of it to restore.
  Future<bool> restore() async {
    await _run(() async => _apply(await _subscriptions.restore()));
    return hasPaidPremium;
  }

  /// Google Play's page for this subscription: change plan, payment or cancel.
  Future<void> openManageSubscription() => _run(
    () => _bridge.invokeVoid('openUrl', {
      'url':
          _paid.managementUrl ??
          'https://play.google.com/store/account/subscriptions',
    }),
  );

  void clearError() {
    _error = null;
    _errorField = null;
    notifyListeners();
  }

  Future<void> _loadTrial() async {
    final user = this.user;
    if (user == null || !_trials.isConfigured) {
      _trialStartedAt = null;
      return;
    }
    try {
      _trialStartedAt = await _trials.startedAt(user);
    } on TrialException catch (e) {
      // Offline with nothing saved yet: keep what we had.
      debugPrint('Free trial not loaded: $e');
    }
  }

  /// A new paid status from RevenueCat (purchase, renewal, expiry...).
  void _apply(PremiumStatus paid) {
    _paid = paid;
    _sync();
  }

  /// Shows the current status and hands it to the blocking service.
  void _sync() {
    final current = status;
    _scheduleEndCheck(current);
    notifyListeners();
    void report(Object e) => debugPrint('Could not update the phone: $e');
    // The blocking service enforces Free/Premium on its own, also when the
    // trial ends while the app is closed or offline.
    _bridge
        .invokeVoid('setPremiumActive', {'active': _paid.isActive})
        .catchError(report);
    _bridge
        .invokeVoid('setTrialEndsAt', {
          'endsAtMillis': _paid.isActive
              ? null
              : trialEndsAt?.millisecondsSinceEpoch,
        })
        .catchError(report);
    // "Your free trial ends tomorrow", or no reminder (cancels an old one).
    final reminder = trialReminderFor(current);
    _bridge
        .invokeVoid('setTrialReminder', {
          'atMillis': reminder?.at.millisecondsSinceEpoch,
          'title': reminder?.title,
          'text': reminder?.text,
        })
        .catchError(report);
  }

  Timer? _endCheck;

  /// While the app is open, look again just after the trial or period ends, so
  /// the screen moves on (to paid, or to Free) without waiting for a restart.
  void _scheduleEndCheck(PremiumStatus status) {
    _endCheck?.cancel();
    final end = status.expiresAt;
    if (!status.isActive || end == null) return;
    final wait = end.difference(DateTime.now()) + const Duration(seconds: 5);
    // Only near ends (Test Store renewals, the last day of a trial).
    if (wait.isNegative || wait > const Duration(days: 1)) return;
    _endCheck = Timer(wait, refresh);
  }

  @override
  void dispose() {
    _endCheck?.cancel();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    await _runOk(action);
  }

  Future<bool> _runOk(Future<void> Function() action) async {
    _busy = true;
    _error = null;
    _errorField = null;
    notifyListeners();
    var ok = true;
    try {
      await action();
    } on SubscriptionException catch (e) {
      _error = e.message;
      ok = false;
    } on AuthException catch (e) {
      _error = e.message;
      _errorField = e.field;
      ok = false;
    } on TrialException catch (e) {
      _error = e.message;
      ok = false;
    } on AppException catch (e) {
      _error = e.message;
      ok = false;
    }
    _busy = false;
    notifyListeners();
    return ok;
  }
}
