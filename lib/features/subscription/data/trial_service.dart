import '../../account/data/auth_service.dart';

/// The app's own free trial: Premium for a few days with no payment method,
/// once per account email. The real one keeps the record in Firestore
/// ([FirestoreTrialService]); tests use a fake.
abstract interface class TrialService {
  /// False when the app was built without Firebase keys.
  bool get isConfigured;

  /// When [user] started their trial, or null if they never did. Works offline
  /// when the record was seen before (Firestore keeps a copy).
  Future<DateTime?> startedAt(AppUser user);

  /// Starts the trial now and returns the start time, as recorded by the
  /// server (the phone's clock can't move it). Needs the internet. If the
  /// trial was already used, returns the original start instead.
  Future<DateTime> start(AppUser user);
}

class TrialException implements Exception {
  const TrialException(this.message);

  final String message;

  @override
  String toString() => message;
}
