/// The signed-in parent.
class AppUser {
  const AppUser({
    required this.id,
    this.email,
    this.name,
    this.emailConfirmed = false,
  });

  /// Stable across phones; also the RevenueCat user ID, so Premium follows the
  /// account.
  final String id;
  final String? email;
  final String? name;

  /// The parent opened the confirmation link. Until then the account can't
  /// start a trial, buy Premium or own a parent PIN: those all rely on email.
  final bool emailConfirmed;
}

/// The parent's account: email and password, kept by Firebase ([FirebaseAuthService]);
/// tests use a fake.
///
/// Not Google sign-in: on Android that adds the parent's Google account (and so
/// their Gmail) to the child's phone, where the child could read the password
/// reset email.
abstract interface class AuthService {
  /// False when the app was built without Firebase keys.
  bool get isConfigured;

  /// Restores the parent who was signed in last time, if any.
  Future<AppUser?> start();

  AppUser? get currentUser;

  /// A new account, signed in. Firebase emails a confirmation link.
  /// Throws an [AuthException] when it failed (email taken, offline, ...).
  Future<AppUser> createAccount(String email, String password);

  /// Throws an [AuthException] for a wrong email or password.
  Future<AppUser> signIn(String email, String password);

  /// Asks Firebase again whether the email was confirmed.
  Future<AppUser?> reload();

  /// Sends the confirmation link again.
  Future<void> sendEmailConfirmation();

  /// Emails a link to choose a new password. Says nothing about whether the
  /// account exists.
  Future<void> sendPasswordReset(String email);

  /// Checks the signed-in account's password again (needs the internet).
  /// Throws an [AuthException] when it's wrong. Used for a forgotten parent PIN.
  Future<void> confirmPassword(String password);

  Future<void> signOut();

  /// Deletes the account for good (Google Play requires apps with accounts to
  /// offer this). Firebase wants the [password] again first.
  Future<void> deleteAccount(String password);
}

/// The form field an [AuthException] is about, so it can be shown right there.
enum AuthField { email, password }

class AuthException implements Exception {
  const AuthException(this.message, {this.field});

  final String message;

  /// Null when it isn't about one field (offline, too many tries, ...).
  final AuthField? field;

  @override
  String toString() => message;
}
