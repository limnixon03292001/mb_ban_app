/// Keys for the services behind Premium, passed in at build time so they stay out
/// of the source code: `flutter run --dart-define-from-file=keys.json` (see
/// keys.example.json). A missing key switches that service off, and the app says
/// so instead of failing.
abstract final class AppKeys {
  /// RevenueCat public SDK key for Android. Use the Test Store key ("test_…")
  /// while developing, never in a build for Google Play.
  static const revenueCatAndroid = String.fromEnvironment(
    'REVENUECAT_ANDROID_KEY',
  );

  // Firebase project values, from google-services.json.
  static const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const firebaseProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
  );
  static const firebaseSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );

  /// Debug builds only: a free trial of this many minutes instead of 3 days, to
  /// test how a trial ends. Leave it out (or 0) normally.
  static const trialMinutes = int.fromEnvironment('TRIAL_MINUTES');

  static bool get hasRevenueCat => revenueCatAndroid.isNotEmpty;

  static bool get hasFirebase =>
      firebaseApiKey.isNotEmpty &&
      firebaseAppId.isNotEmpty &&
      firebaseProjectId.isNotEmpty;
}
