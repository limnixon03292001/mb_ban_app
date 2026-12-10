import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../../core/config/app_keys.dart';
import '../domain/premium_plan.dart';
import '../domain/premium_status.dart';
import 'subscription_service.dart';

/// Premium through RevenueCat, which handles Google Play Billing (and later the
/// App Store): it checks every purchase with the store and keeps the status, so
/// the app needs no server of its own.
///
/// RevenueCat setup this code expects:
/// * an entitlement [entitlementId] ("ban_app_pro") that both plans unlock;
/// * a current offering with a monthly and an annual package, each with a
///   3-day free trial for new customers (set in Google Play Console);
/// * Restore behavior "Keep with original App User ID": purchases belong to the
///   signed-in parent's account, not to whoever restores them.
class RevenueCatSubscriptionService implements SubscriptionService {
  RevenueCatSubscriptionService([this._apiKey = AppKeys.revenueCatAndroid]);

  /// The RevenueCat entitlement both plans unlock.
  static const entitlementId = 'ban_app_pro';

  final String _apiKey;
  bool _started = false;
  void Function(PremiumStatus status)? _listener;

  @override
  bool get isConfigured => _apiKey.isNotEmpty;

  @override
  set onStatusChanged(void Function(PremiumStatus status)? listener) =>
      _listener = listener;

  @override
  Future<void> start({String? userId}) async {
    if (!isConfigured || _started) return;
    final configuration = PurchasesConfiguration(_apiKey)..appUserID = userId;
    // Debug builds log what RevenueCat does (logins, restores, transfers).
    if (kDebugMode) await Purchases.setLogLevel(LogLevel.debug);
    await _guard(() => Purchases.configure(configuration));
    Purchases.addCustomerInfoUpdateListener(
      (info) => _listener?.call(_statusOf(info)),
    );
    _started = true;
  }

  @override
  Future<PremiumStatus> getStatus({bool fresh = false}) async {
    if (!_started) return PremiumStatus.free;
    if (fresh) await _guard(Purchases.invalidateCustomerInfoCache);
    return _statusOf(await _guard(Purchases.getCustomerInfo));
  }

  @override
  Future<List<PremiumPlan>> getPlans() async {
    if (!_started) return const [];
    final offering = (await _guard(Purchases.getOfferings)).current;
    return [
      if (offering?.annual case final annual?)
        _planOf(annual, PlanPeriod.annual),
      if (offering?.monthly case final monthly?)
        _planOf(monthly, PlanPeriod.monthly),
    ];
  }

  @override
  Future<PremiumStatus?> purchase(PremiumPlan plan) async {
    final package = plan.handle;
    if (package is! Package) {
      throw const SubscriptionException('This plan can’t be bought.');
    }
    try {
      final result = await Purchases.purchase(PurchaseParams.package(package));
      return _statusOf(result.customerInfo);
    } on PlatformException catch (e) {
      final code = PurchasesErrorHelper.getErrorCode(e);
      if (code == PurchasesErrorCode.purchaseCancelledError) return null;
      throw SubscriptionException(_messageFor(code, e));
    }
  }

  @override
  Future<PremiumStatus> restore() async =>
      _statusOf(await _guard(Purchases.restorePurchases));

  @override
  Future<PremiumStatus> logIn(String userId) async {
    if (!_started) return PremiumStatus.free;
    final result = await _guard(() => Purchases.logIn(userId));
    return _statusOf(result.customerInfo);
  }

  @override
  Future<PremiumStatus> logOut() async {
    if (!_started || await Purchases.isAnonymous) return getStatus();
    return _statusOf(await _guard(Purchases.logOut));
  }

  PremiumStatus _statusOf(CustomerInfo info) {
    final entitlement = info.entitlements.active[entitlementId];
    if (entitlement == null) {
      return PremiumStatus(isActive: false, managementUrl: info.managementURL);
    }
    return PremiumStatus(
      isActive: true,
      isTrial: entitlement.periodType == PeriodType.trial,
      willRenew: entitlement.willRenew,
      hasBillingIssue: entitlement.billingIssueDetectedAt != null,
      expiresAt: DateTime.tryParse(entitlement.expirationDate ?? '')?.toLocal(),
      productId: entitlement.productIdentifier,
      managementUrl: info.managementURL,
    );
  }

  PremiumPlan _planOf(Package package, PlanPeriod period) {
    final product = package.storeProduct;
    return PremiumPlan(
      id: package.identifier,
      period: period,
      price: product.price,
      priceString: product.priceString,
      pricePerMonthString: period == PlanPeriod.annual
          ? product.pricePerMonthString
          : null,
      freeTrialDays: _freeTrialDays(product),
      handle: package,
      productId: product.identifier,
    );
  }

  /// Google Play lists only the offers this parent is eligible for, so a free
  /// phase here means they can have the trial. The App Store and RevenueCat's
  /// Test Store describe it as a free introductory price instead.
  static int? _freeTrialDays(StoreProduct product) {
    final freePeriod = product.defaultOption?.freePhase?.billingPeriod;
    if (freePeriod != null) return _days(freePeriod.unit, freePeriod.value);
    final intro = product.introductoryPrice;
    if (intro != null && intro.price == 0) {
      return _days(intro.periodUnit, intro.periodNumberOfUnits);
    }
    return null;
  }

  static int? _days(PeriodUnit unit, int value) => switch (unit) {
    PeriodUnit.day => value,
    PeriodUnit.week => value * 7,
    PeriodUnit.month => value * 30,
    PeriodUnit.year => value * 365,
    PeriodUnit.unknown => null,
  };

  static Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on PlatformException catch (e) {
      throw SubscriptionException(
        _messageFor(PurchasesErrorHelper.getErrorCode(e), e),
      );
    }
  }

  static String _messageFor(PurchasesErrorCode code, PlatformException e) =>
      switch (code) {
        PurchasesErrorCode.networkError =>
          'No internet connection. Check it and try again.',
        PurchasesErrorCode.purchaseNotAllowedError =>
          'Purchases aren’t allowed on this phone or Google account.',
        PurchasesErrorCode.paymentPendingError =>
          'The payment is waiting for approval. Premium starts as soon as '
              'it’s approved.',
        // Premium stays with the parent account that bought it ("Keep with
        // original App User ID"), so Restore can't move it to this one.
        PurchasesErrorCode.productAlreadyPurchasedError =>
          'This Google Play account already pays for Premium on another '
              'parent account. Sign in to that account to use it, or change '
              'the plan in Google Play.',
        PurchasesErrorCode.storeProblemError =>
          'Google Play had a problem. Please try again in a moment.',
        _ => e.message ?? 'Something went wrong. Please try again.',
      };
}
