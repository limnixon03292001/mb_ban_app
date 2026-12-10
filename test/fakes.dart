import 'package:app_1_ban_app/features/account/data/auth_service.dart';
import 'package:app_1_ban_app/features/subscription/data/subscription_service.dart';
import 'package:app_1_ban_app/features/subscription/data/trial_service.dart';
import 'package:app_1_ban_app/features/subscription/domain/premium_plan.dart';
import 'package:app_1_ban_app/features/subscription/domain/premium_status.dart';

const annualPlan = PremiumPlan(
  id: r'$rc_annual',
  period: PlanPeriod.annual,
  price: 24.99,
  priceString: r'$24.99',
  pricePerMonthString: r'$2.08',
  freeTrialDays: 3,
  productId: 'premium:yearly',
);

const monthlyPlan = PremiumPlan(
  id: r'$rc_monthly',
  period: PlanPeriod.monthly,
  price: 3.99,
  priceString: r'$3.99',
  freeTrialDays: 3,
  productId: 'premium:monthly',
);

/// RevenueCat stand-in: Premium per account, purchases that succeed (or are
/// cancelled with [cancelNextPurchase]).
class FakeSubscriptionService implements SubscriptionService {
  FakeSubscriptionService({bool premium = false, this.configured = true})
    : _anonymousPremium = premium;

  final bool configured;
  bool _anonymousPremium;
  String? _userId;

  /// Accounts that bought Premium (e.g. on another phone).
  final Set<String> premiumAccounts = {};

  /// The plan those accounts pay for.
  String paidProductId = 'premium:yearly';
  final List<PremiumPlan> purchased = [];
  bool cancelNextPurchase = false;
  void Function(PremiumStatus status)? _listener;

  PremiumStatus get _status {
    final active = _userId == null
        ? _anonymousPremium
        : premiumAccounts.contains(_userId);
    return active
        ? PremiumStatus(
            isActive: true,
            willRenew: true,
            // A paid yearly plan, bought now.
            expiresAt: DateTime.now().add(const Duration(days: 365)),
            productId: paidProductId,
          )
        : PremiumStatus.free;
  }

  /// Simulates RevenueCat reporting a change, e.g. Premium ending.
  void setPremium(bool active) {
    if (_userId == null) {
      _anonymousPremium = active;
    } else {
      active ? premiumAccounts.add(_userId!) : premiumAccounts.remove(_userId);
    }
    _listener?.call(_status);
  }

  @override
  bool get isConfigured => configured;

  @override
  set onStatusChanged(void Function(PremiumStatus status)? listener) =>
      _listener = listener;

  @override
  Future<void> start({String? userId}) async => _userId = userId;

  @override
  Future<PremiumStatus> getStatus({bool fresh = false}) async => _status;

  @override
  Future<List<PremiumPlan>> getPlans() async => [annualPlan, monthlyPlan];

  @override
  Future<PremiumStatus?> purchase(PremiumPlan plan) async {
    if (cancelNextPurchase) {
      cancelNextPurchase = false;
      return null;
    }
    purchased.add(plan);
    if (_userId == null) {
      _anonymousPremium = true;
    } else {
      premiumAccounts.add(_userId!);
    }
    return _status;
  }

  @override
  Future<PremiumStatus> restore() async => _status;

  @override
  Future<PremiumStatus> logIn(String userId) async {
    _userId = userId;
    return _status;
  }

  @override
  Future<PremiumStatus> logOut() async {
    _userId = null;
    _anonymousPremium = false;
    return _status;
  }
}

/// Firebase accounts stand-in. Two confirmed accounts exist: the parent
/// ([user], [password]) and [kid].
class FakeAuthService implements AuthService {
  FakeAuthService({this.configured = true}) {
    _accounts[user.email!] = _FakeAccount(user.id, password, confirmed: true);
    _accounts[kid.email!] = _FakeAccount(kid.id, password, confirmed: true);
  }

  final bool configured;
  static const user = AppUser(
    id: 'parent-1',
    email: 'parent@example.com',
    emailConfirmed: true,
  );
  static const kid = AppUser(
    id: 'kid-1',
    email: 'kid@example.com',
    emailConfirmed: true,
  );
  static const password = 'secret-password';

  final Map<String, _FakeAccount> _accounts = {};
  String? _currentEmail;
  bool deleted = false;

  /// Emails Firebase would have sent.
  final List<String> confirmationsSentTo = [];
  final List<String> passwordResetsSentTo = [];

  /// The parent opens the confirmation link (on their own phone).
  void confirm(String email) => _accounts[email]!.confirmed = true;

  @override
  bool get isConfigured => configured;

  @override
  AppUser? get currentUser {
    final email = _currentEmail;
    if (email == null) return null;
    final account = _accounts[email]!;
    return AppUser(
      id: account.id,
      email: email,
      emailConfirmed: account.confirmed,
    );
  }

  @override
  Future<AppUser?> start() async => currentUser;

  @override
  Future<AppUser> createAccount(String email, String password) async {
    if (_accounts.containsKey(email)) {
      throw const AuthException(
        'There’s already an account with this email. Sign in instead.',
        field: AuthField.email,
      );
    }
    _accounts[email] = _FakeAccount('new-${_accounts.length}', password);
    _currentEmail = email;
    confirmationsSentTo.add(email);
    return currentUser!;
  }

  @override
  Future<AppUser> signIn(String email, String password) async {
    if (_accounts[email]?.password != password) {
      throw const AuthException(
        'Wrong email or password.',
        field: AuthField.password,
      );
    }
    _currentEmail = email;
    return currentUser!;
  }

  @override
  Future<AppUser?> reload() async => currentUser;

  @override
  Future<void> sendEmailConfirmation() async =>
      confirmationsSentTo.add(_currentEmail!);

  @override
  Future<void> sendPasswordReset(String email) async =>
      passwordResetsSentTo.add(email);

  @override
  Future<void> confirmPassword(String password) async {
    if (_accounts[_currentEmail]?.password != password) {
      throw const AuthException(
        'Wrong email or password.',
        field: AuthField.password,
      );
    }
  }

  @override
  Future<void> signOut() async => _currentEmail = null;

  @override
  Future<void> deleteAccount(String password) async {
    if (_accounts[_currentEmail]?.password != password) {
      throw const AuthException(
        'Wrong email or password.',
        field: AuthField.password,
      );
    }
    _accounts.remove(_currentEmail);
    deleted = true;
    _currentEmail = null;
  }
}

class _FakeAccount {
  _FakeAccount(this.id, this.password, {this.confirmed = false});

  final String id;
  final String password;
  bool confirmed;
}

/// Firestore stand-in for the app's free trial: one start per email.
class FakeTrialService implements TrialService {
  FakeTrialService({this.configured = true});

  final bool configured;

  /// When each account started its trial.
  final Map<String, DateTime> started = {};

  /// Starting a trial fails as if the phone were offline.
  bool offline = false;

  @override
  bool get isConfigured => configured;

  @override
  Future<DateTime?> startedAt(AppUser user) async => started[user.email];

  @override
  Future<DateTime> start(AppUser user) async {
    if (offline) {
      throw const TrialException(
        'Connect to the internet to start your free trial, then try again.',
      );
    }
    return started.putIfAbsent(user.email!, DateTime.now);
  }
}
