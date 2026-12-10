import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/config/app_keys.dart';
import '../../account/data/auth_service.dart';
import 'trial_service.dart';

/// Free-trial records in Firestore: `trials/{email}` with the server time the
/// trial started. Keyed by the account's email, not the Firebase user
/// ID, so deleting the account and signing up again doesn't give a new trial.
///
/// The security rules (docs/premium_setup.md) let a signed-in parent read and
/// create only their own record, with the server's time, and never change or
/// delete it.
class FirestoreTrialService implements TrialService {
  static const _collection = 'trials';

  @override
  bool get isConfigured => AppKeys.hasFirebase;

  DocumentReference<Map<String, Object?>> _doc(AppUser user) {
    final email = user.email?.trim().toLowerCase();
    if (email == null || email.isEmpty) {
      throw const TrialException('This account has no email address.');
    }
    return FirebaseFirestore.instance.collection(_collection).doc(email);
  }

  @override
  Future<DateTime?> startedAt(AppUser user) async {
    try {
      // Server if reachable, otherwise the copy Firestore keeps on the phone.
      final snapshot = await _doc(user).get();
      return _startOf(snapshot);
    } on FirebaseException catch (e) {
      throw TrialException(_messageFor(e));
    }
  }

  @override
  Future<DateTime> start(AppUser user) async {
    final doc = _doc(user);
    try {
      final existing = await doc.get(const GetOptions(source: Source.server));
      final previous = _startOf(existing);
      if (previous != null) return previous;
      // A write only finishes once the server has it; offline it would wait
      // forever, so give up after a while.
      await doc
          .set({'startedAt': FieldValue.serverTimestamp()})
          .timeout(const Duration(seconds: 15));
      final created = await doc.get(const GetOptions(source: Source.server));
      final start = _startOf(created);
      if (start == null) {
        throw const TrialException('The free trial couldn’t be started.');
      }
      return start;
    } on TimeoutException {
      throw const TrialException(_offline);
    } on FirebaseException catch (e) {
      throw TrialException(_messageFor(e));
    }
  }

  static DateTime? _startOf(DocumentSnapshot<Map<String, Object?>> snapshot) {
    final value = snapshot.data()?['startedAt'];
    return value is Timestamp ? value.toDate() : null;
  }

  static const _offline =
      'Connect to the internet to start your free trial, then try again.';

  static String _messageFor(FirebaseException e) => switch (e.code) {
    'unavailable' => _offline,
    'permission-denied' => 'The free trial isn’t available for this account.',
    _ => e.message ?? 'Something went wrong. Please try again.',
  };
}
