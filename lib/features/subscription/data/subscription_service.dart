import '../domain/premium_plan.dart';
import '../domain/premium_status.dart';

/// Buying and checking Premium. The real one is RevenueCat
/// ([RevenueCatSubscriptionService]); tests use a fake.
abstract interface class SubscriptionService {
  /// False when the app was built without a RevenueCat key. Premium can't be
  /// bought then, and the app says so.
  bool get isConfigured;

  /// Starts the service for [userId] (the signed-in parent), or for an
  /// anonymous user when null. Call once, before anything else.
  Future<void> start({String? userId});

  /// [fresh] asks the server instead of using the copy saved on the phone,
  /// e.g. once a trial or period has ended.
  Future<PremiumStatus> getStatus({bool fresh = false});

  /// Called whenever the status changes, e.g. after a renewal or on another
  /// phone with the same account.
  set onStatusChanged(void Function(PremiumStatus status)? listener);

  /// The monthly and annual plan, with this parent's prices and trial.
  Future<List<PremiumPlan>> getPlans();

  /// Opens the store's purchase sheet. Returns the new status, or null when the
  /// parent cancelled. Throws a [SubscriptionException] when it failed.
  Future<PremiumStatus?> purchase(PremiumPlan plan);

  /// Finds purchases made with this account (or this Google Play account).
  Future<PremiumStatus> restore();

  /// Links Premium to the signed-in parent, so it works on all their phones.
  Future<PremiumStatus> logIn(String userId);

  /// Back to an anonymous user (after signing out).
  Future<PremiumStatus> logOut();
}

class SubscriptionException implements Exception {
  const SubscriptionException(this.message);

  final String message;

  @override
  String toString() => message;
}
