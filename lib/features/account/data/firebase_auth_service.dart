import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../core/config/app_keys.dart';
import 'auth_service.dart';

/// Email and password accounts through Firebase Authentication: Firebase keeps
/// the accounts (passwords only as hashes) and sends the confirmation and
/// password reset emails.
///
/// Firebase is set up from [AppKeys] instead of google-services.json, so the app
/// still builds (with accounts switched off) without the Firebase files.
class FirebaseAuthService implements AuthService {
  bool _started = false;
  AppUser? _user;

  @override
  bool get isConfigured => AppKeys.hasFirebase;

  @override
  AppUser? get currentUser => _user;

  FirebaseAuth get _auth => FirebaseAuth.instance;

  @override
  Future<AppUser?> start() async {
    if (!isConfigured) return null;
    if (!_started) {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: const FirebaseOptions(
            apiKey: AppKeys.firebaseApiKey,
            appId: AppKeys.firebaseAppId,
            projectId: AppKeys.firebaseProjectId,
            messagingSenderId: AppKeys.firebaseSenderId,
          ),
        );
      }
      _started = true;
    }
    return _user = _userOf(_auth.currentUser);
  }

  @override
  Future<AppUser> createAccount(String email, String password) =>
      _guard(() async {
        final result = await _auth.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        await result.user!.sendEmailVerification();
        return _user = _userOf(result.user)!;
      });

  @override
  Future<AppUser> signIn(String email, String password) => _guard(() async {
    final result = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return _user = _userOf(result.user)!;
  });

  @override
  Future<AppUser?> reload() => _guard(() async {
    final user = _auth.currentUser;
    if (user == null) return _user = null;
    await user.reload();
    final fresh = _auth.currentUser;
    // A new token, so Firestore and our server see "email confirmed" too.
    if (fresh != null && fresh.emailVerified) await fresh.getIdToken(true);
    return _user = _userOf(fresh);
  });

  @override
  Future<void> sendEmailConfirmation() => _guard(() async {
    await _auth.currentUser?.sendEmailVerification();
  });

  @override
  Future<void> sendPasswordReset(String email) => _guard(() async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      // Don't tell anyone typing an address whether it has an account.
      if (e.code != 'user-not-found') rethrow;
    }
  });

  @override
  Future<void> confirmPassword(String password) => _guard(() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthException('Sign in to your parent account first.');
    }
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: user.email!, password: password),
    );
  });

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    _user = null;
  }

  @override
  Future<void> deleteAccount(String password) => _guard(() async {
    final user = _auth.currentUser;
    if (user == null) return;
    // Firebase only deletes after a recent sign-in: confirm the password.
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: user.email!, password: password),
    );
    await user.delete();
    _user = null;
  });

  Future<T> _guard<T>(Future<T> Function() action) async {
    if (!_started) {
      throw const AuthException('Accounts aren’t set up in this version.');
    }
    try {
      return await action();
    } on FirebaseAuthException catch (e) {
      throw _exceptionFor(e);
    }
  }

  static AppUser? _userOf(User? user) => user == null
      ? null
      : AppUser(
          id: user.uid,
          email: user.email,
          name: user.displayName,
          emailConfirmed: user.emailVerified,
        );

  static AuthException _exceptionFor(FirebaseAuthException e) =>
      switch (e.code) {
        'network-request-failed' => const AuthException(
          'No internet connection. Check it and try again.',
        ),
        'invalid-email' => const AuthException(
          'That doesn’t look like an email address.',
          field: AuthField.email,
        ),
        'email-already-in-use' => const AuthException(
          'There’s already an account with this email. Sign in instead.',
          field: AuthField.email,
        ),
        'weak-password' => const AuthException(
          'Choose a longer password (at least 8 characters).',
          field: AuthField.password,
        ),
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' ||
        'INVALID_LOGIN_CREDENTIALS' => const AuthException(
          'Wrong email or password.',
          field: AuthField.password,
        ),
        'too-many-requests' => const AuthException(
          'Too many tries. Wait a few minutes and try again.',
        ),
        'user-disabled' => const AuthException(
          'This account has been switched off.',
        ),
        'requires-recent-login' => const AuthException(
          'Please sign in again first.',
        ),
        _ => AuthException(e.message ?? 'That didn’t work. Please try again.'),
      };
}
