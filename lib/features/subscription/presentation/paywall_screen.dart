import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/formatting/date_format.dart';
import '../../../core/formatting/duration_format.dart';
import '../../../core/ui/app_tokens.dart';
import '../../../core/ui/cards.dart';
import '../../../core/ui/tone.dart';
import '../../account/presentation/account_screen.dart';
import '../domain/app_trial.dart';
import '../domain/premium_plan.dart';
import '../domain/premium_status.dart';
import 'premium_controller.dart';
import 'premium_scope.dart';

/// What the parent was trying to do when the paywall opened; decides the
/// headline.
enum PaywallReason {
  /// Blocking a 3rd app.
  moreApps('Block every game that needs it.'),

  /// Set times or a daily time limit.
  timeRules('Let games in at the right times.'),

  /// From Settings or the end of setup.
  general('Protect every game, your way.');

  const PaywallReason(this.headline);

  final String headline;
}

/// Opens the paywall. It closes itself once Premium is active.
Future<void> showPaywall(BuildContext context, PaywallReason reason) =>
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => PaywallScreen(reason: reason),
      ),
    );

/// The monthly and annual plan, with the free trial and the terms Google Play
/// requires next to the button. Shown only after a parent's action, never on
/// the screen a child sees.
class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key, required this.reason});

  final PaywallReason reason;

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    // After the first frame: loading notifies listeners.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final premium = PremiumScope.read(context);
      premium.clearError();
      if (premium.canBuy) premium.loadPlans();
    });
  }

  PremiumPlan? _selected(List<PremiumPlan> plans) {
    if (plans.isEmpty) return null;
    // The annual plan first and chosen by default: the better deal.
    return plans.where((p) => p.id == _selectedId).firstOrNull ?? plans.first;
  }

  Future<void> _continue(PremiumController premium, PremiumPlan plan) async {
    // Sign in first, so Premium follows the account to other phones. Builds
    // without sign-in set up (Firebase keys) buy for this phone only.
    var justSignedIn = false;
    if (!premium.isSignedIn && premium.canSignIn) {
      if (!await ensureParentAccount(context)) return;
      justSignedIn = true;
    }
    // The account may already pay for Premium (e.g. bought on another phone):
    // buying again would charge twice, so stop and say what it has.
    // (A free trial doesn't stop the purchase: they chose to subscribe.)
    if (premium.hasPaidPremium) {
      return _done(
        alreadySubscribedText(
          premium,
          chosen: plan,
          justSignedIn: justSignedIn,
        ),
      );
    }
    if (await premium.purchase(plan)) _done('Premium is on. Thank you!');
  }

  /// The app's own trial: sign in (if needed), recorded once per account, no
  /// payment. If this account already has Premium, that's fine too.
  Future<void> _startTrial(PremiumController premium) async {
    if (!await ensureParentAccount(context)) return;
    if (!await premium.startTrial()) return;
    final end = premium.status.expiresAt;
    _done(
      premium.status.isTrial && end != null
          ? 'Your free trial has started. Premium until '
                '${formatDate(end)}, ${formatTimeOf(end)}.'
          : 'Premium is on for this phone.',
    );
  }

  Future<void> _restore(PremiumController premium) async {
    final found = await premium.restore();
    if (found) {
      _done(restoreResultText(premium, found: true));
    } else if (premium.error == null && mounted) {
      showChangeToast(context, restoreResultText(premium, found: false));
    }
  }

  Future<void> _signIn(PremiumController premium) async {
    if (!await ensureParentAccount(context, mode: AccountMode.signIn)) return;
    if (premium.isPremium) {
      _done(signedInText(premium));
    } else if (mounted) {
      showChangeToast(context, signedInText(premium));
    }
  }

  void _done(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
        persist: false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final premium = PremiumScope.of(context);
    final plans = premium.plans ?? const <PremiumPlan>[];
    final plan = _selected(plans);
    // The app's own free trial, while this parent can still have it.
    final trialMode = premium.canStartTrial;
    final monthly = plans.where((p) => p.period == PlanPeriod.monthly);
    final saving = monthly.isEmpty
        ? null
        : annualSavingPercent(
            monthly.first,
            plans.firstWhere(
              (p) => p.period == PlanPeriod.annual,
              orElse: () => monthly.first,
            ),
          );

    final textButtonStyle = TextButton.styleFrom(
      foregroundColor: _PaywallColors.text,
    );
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: _PaywallColors.gradient),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: _PaywallColors.text,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          // Light status bar icons on the dark gradient.
          systemOverlayStyle: SystemUiOverlayStyle.light,
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Stack(
          children: [
            const Positioned.fill(child: _BackgroundIcons()),
            ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.edge,
                0,
                AppSpace.edge,
                AppSpace.edge,
              ),
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: _PremiumBadge(),
                ),
                const SizedBox(height: AppSpace.sm),
                Text(
                  widget.reason.headline,
                  style: AppText.headline.copyWith(color: _PaywallColors.text),
                ),
                const SizedBox(height: AppSpace.xs),
                Text(
                  'Premium unlocks everything, on all your children’s phones.',
                  style: AppText.lead.copyWith(color: _PaywallColors.soft),
                ),
                const SizedBox(height: AppSpace.lg),
                const _Benefit('Block as many apps and games as you need'),
                const _Benefit('Set play times and daily limits for each game'),
                const _Benefit('One account for all your children’s phones'),
                const SizedBox(height: AppSpace.lg),
                if (trialMode) ...[
                  const _TrialOffer(),
                  const SizedBox(height: AppSpace.lg),
                  Text(
                    'Or subscribe now',
                    style: AppText.section.copyWith(color: _PaywallColors.text),
                  ),
                  const SizedBox(height: AppSpace.sm),
                ],
                ..._plansSection(premium, plans, plan, saving),
                if (trialMode && plan != null) ...[
                  const SizedBox(height: AppSpace.xxs),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      // The app's outlined buttons are white; here it's an
                      // outline on the violet, or its white text vanishes.
                      backgroundColor: Colors.transparent,
                      disabledBackgroundColor: Colors.transparent,
                      foregroundColor: _PaywallColors.text,
                      disabledForegroundColor: _PaywallColors.soft,
                      side: const BorderSide(
                        color: _PaywallColors.text,
                        width: 1.5,
                      ),
                    ),
                    onPressed: premium.isBusy
                        ? null
                        : () => _continue(premium, plan),
                    child: Text('Subscribe ${_planName(plan)}'),
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Text(
                    _terms(plan),
                    textAlign: TextAlign.center,
                    style: AppText.small.copyWith(color: _PaywallColors.soft),
                  ),
                ],
                // Said once: starting the trial or buying begins with the
                // account.
                if ((trialMode || plan != null) &&
                    !premium.isSignedIn &&
                    premium.canSignIn) ...[
                  const SizedBox(height: AppSpace.md),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.account_circle_outlined,
                        size: 18,
                        color: _PaywallColors.soft,
                      ),
                      const SizedBox(width: AppSpace.xs),
                      Expanded(
                        child: Text(
                          'You’ll create a parent account first (email and '
                          'password), so Premium works on all your children’s '
                          'phones.',
                          style: AppText.small.copyWith(
                            color: _PaywallColors.soft,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (premium.error case final error?) ...[
                  const SizedBox(height: AppSpace.sm),
                  NoteCard(text: error, tone: Tone.attention),
                ],
                const SizedBox(height: AppSpace.sm),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    TextButton(
                      style: textButtonStyle,
                      onPressed: premium.isBusy || !premium.canBuy
                          ? null
                          : () => _restore(premium),
                      child: const Text('Restore purchases'),
                    ),
                    if (!premium.isSignedIn && premium.canSignIn)
                      TextButton(
                        style: textButtonStyle,
                        onPressed: premium.isBusy
                            ? null
                            : () => _signIn(premium),
                        child: const Text('I already have Premium'),
                      ),
                    TextButton(
                      style: textButtonStyle,
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Not now'),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.edge,
              AppSpace.xs,
              AppSpace.edge,
              AppSpace.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // White on the dark gradient: the one thing to tap.
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: _PaywallColors.text,
                    foregroundColor: AppColors.plum,
                    disabledBackgroundColor: _PaywallColors.text.withValues(
                      alpha: 0.5,
                    ),
                    disabledForegroundColor: AppColors.plum.withValues(
                      alpha: 0.6,
                    ),
                  ),
                  onPressed: premium.isBusy
                      ? null
                      : trialMode
                      ? () => _startTrial(premium)
                      : plan == null
                      ? null
                      : () => _continue(premium, plan),
                  child: premium.isBusy
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: AppColors.plum,
                          ),
                        )
                      : Text(
                          trialMode
                              ? 'Start $appTrialDays-day free trial'
                              : 'Subscribe',
                        ),
                ),
                if (trialMode) ...[
                  const SizedBox(height: AppSpace.xs),
                  Text(
                    'No payment needed. Nothing is charged when it ends.',
                    textAlign: TextAlign.center,
                    style: AppText.small.copyWith(color: _PaywallColors.soft),
                  ),
                ] else if (plan != null) ...[
                  const SizedBox(height: AppSpace.xs),
                  Text(
                    _terms(plan),
                    textAlign: TextAlign.center,
                    style: AppText.small.copyWith(color: _PaywallColors.soft),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _plansSection(
    PremiumController premium,
    List<PremiumPlan> plans,
    PremiumPlan? selected,
    int? saving,
  ) {
    if (!premium.canBuy) {
      return const [
        NoteCard(
          tone: Tone.attention,
          text: 'Premium can’t be bought in this version of the app yet.',
        ),
      ];
    }
    if (premium.plans == null) {
      return const [
        Padding(
          padding: EdgeInsets.all(AppSpace.lg),
          child: Center(
            child: CircularProgressIndicator(color: _PaywallColors.text),
          ),
        ),
      ];
    }
    if (plans.isEmpty) {
      return [
        const NoteCard(
          tone: Tone.attention,
          text: 'The plans couldn’t be loaded. Check the internet connection.',
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: _PaywallColors.text),
          onPressed: premium.loadPlans,
          child: const Text('Try again'),
        ),
      ];
    }
    return [
      for (final plan in plans) ...[
        _PlanCard(
          plan: plan,
          selected: plan == selected,
          saving: plan.period == PlanPeriod.annual ? saving : null,
          onTap: () => setState(() => _selectedId = plan.id),
        ),
        const SizedBox(height: 10),
      ],
    ];
  }

  /// Google Play policy: the price, that it renews automatically, and how to
  /// cancel, next to the button. (The free trial is the app's own, with no
  /// payment, so plans are sold without a store trial.)
  static String _terms(PremiumPlan plan) {
    final per = plan.period == PlanPeriod.annual ? 'a year' : 'a month';
    return '${plan.priceString} $per. Renews automatically until you cancel '
        'in Google Play.';
  }

  static String _planName(PremiumPlan plan) => _periodName(plan.period);
}

/// The paywall's own colours: a deep violet gradient, light text on it.
abstract final class _PaywallColors {
  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.plumPressed, AppColors.plum, Color(0xFF553595)],
    stops: [0, 0.45, 1],
  );

  /// Headings and buttons.
  static const text = AppColors.surface;

  /// Supporting text: soft lilac, still easy to read on the darkest violet.
  static const soft = Color(0xFFD9CCF5);
}

/// "★ Premium" in gold at the top.
class _PremiumBadge extends StatelessWidget {
  const _PremiumBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 5, 12, 5),
      decoration: BoxDecoration(
        color: AppColors.amber,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, size: 16, color: AppColors.amberInk),
          const SizedBox(width: 4),
          Text(
            'Premium',
            style: AppText.labelSmall.copyWith(color: AppColors.amberInk),
          ),
        ],
      ),
    );
  }
}

/// Big, faint icons behind the content: games, locks, timers. Decoration
/// only, so screen readers skip them.
class _BackgroundIcons extends StatelessWidget {
  const _BackgroundIcons();

  static const _icons = [
    (Icons.sports_esports_rounded, Alignment(-1.25, -0.8), 130.0, -0.3),
    (Icons.star_rounded, Alignment(0.6, -1.02), 56.0, 0.4),
    (Icons.lock_rounded, Alignment(1.2, -0.42), 96.0, 0.25),
    (Icons.timer_rounded, Alignment(-1.15, 0.12), 86.0, 0.2),
    (Icons.shield_rounded, Alignment(1.25, 0.5), 140.0, -0.2),
    (Icons.star_rounded, Alignment(-0.3, 0.62), 40.0, -0.5),
    (Icons.videogame_asset_rounded, Alignment(-0.75, 1.08), 110.0, 0.15),
  ];

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Stack(
          children: [
            for (final (icon, alignment, size, angle) in _icons)
              Align(
                alignment: alignment,
                child: Transform.rotate(
                  angle: angle,
                  child: Icon(
                    icon,
                    size: size,
                    color: AppColors.surface.withValues(alpha: 0.07),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: Tone.protected.background,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.check_rounded,
            size: 16,
            color: Tone.protected.foreground,
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Text(
            text,
            style: AppText.body.copyWith(color: _PaywallColors.text),
          ),
        ),
      ],
    ),
  );
}

/// One plan: name, price, and for the annual plan the monthly price and saving.
class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.selected,
    required this.onTap,
    this.saving,
  });

  final PremiumPlan plan;
  final bool selected;
  final int? saving;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final annual = plan.period == PlanPeriod.annual;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.row),
      side: BorderSide(
        color: selected ? AppColors.mintDot : Colors.transparent,
        width: 3,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: AppColors.surface,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected ? AppColors.mintInk : AppColors.buttonBorder,
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: AppSpace.xs,
                        runSpacing: AppSpace.xxs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            annual ? 'Yearly' : 'Monthly',
                            style: AppText.label,
                          ),
                          if (saving != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Tone.protected.background,
                                borderRadius: BorderRadius.circular(100),
                              ),
                              child: Text(
                                'Save $saving%',
                                style: AppText.smallStrong.copyWith(
                                  color: Tone.protected.foreground,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${plan.priceString} ${annual ? 'a year' : 'a month'}',
                        style: AppText.body.copyWith(
                          fontSize: 14,
                          color: AppColors.body,
                        ),
                      ),
                    ],
                  ),
                ),
                if (annual && plan.pricePerMonthString != null) ...[
                  const SizedBox(width: AppSpace.xs),
                  Text(
                    '${plan.pricePerMonthString}\n/month',
                    textAlign: TextAlign.end,
                    style: AppText.smallStrong,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Subscribing to [chosen] on an account that already pays for Premium:
/// nothing is bought. Says which plan it has, and how to switch when the
/// parent picked the other one.
String alreadySubscribedText(
  PremiumController premium, {
  required PremiumPlan chosen,
  bool justSignedIn = false,
}) {
  final start = justSignedIn ? 'Signed in. ' : '';
  final current = premium.paidPeriod;
  if (current == null) {
    return '${start}You already have Premium, so nothing was bought.';
  }
  final has = 'You already have Premium ${_periodName(current)}';
  if (current == chosen.period) {
    return '$start$has, so nothing was bought. It’s on for this phone.';
  }
  return '$start$has, so nothing was bought. To switch to '
      '${_periodName(chosen.period)}, open Settings › Premium › Manage '
      'subscription.';
}

/// "Yearly" / "Monthly": the plan as a title (banner, Settings).
String planTitle(PlanPeriod period) => switch (period) {
  PlanPeriod.monthly => 'Monthly',
  PlanPeriod.annual => 'Yearly',
};

String _periodName(PlanPeriod period) => switch (period) {
  PlanPeriod.monthly => 'monthly',
  PlanPeriod.annual => 'yearly',
};

/// After signing in: paid Premium, the free trial, or Free on this account.
String signedInText(PremiumController premium) {
  if (premium.hasPaidPremium) {
    return 'Signed in. Your Premium is on for this phone.';
  }
  final status = premium.status;
  final trialEnd = status.expiresAt;
  if (status.isTrial && trialEnd != null) {
    return 'Signed in. Your free trial goes on until ${formatDate(trialEnd)}, '
        '${formatTimeOf(trialEnd)}.';
  }
  return 'Signed in. This account has no Premium yet.';
}

/// After "Restore purchases": found a paid subscription, or not. During the
/// free trial, says the trial carries on (it isn't a purchase).
String restoreResultText(PremiumController premium, {required bool found}) {
  if (found) return 'Premium is back on.';
  final status = premium.status;
  final trialEnd = status.expiresAt;
  if (status.isTrial && trialEnd != null) {
    return 'No purchase found for this account. Your free trial goes on until '
        '${formatDate(trialEnd)}, ${formatTimeOf(trialEnd)}.';
  }
  return 'No Premium found for this account.';
}

/// "Free trial until 13 Dec", "Renews on 13 Dec 2027"…: for Settings.
String describePremium(PremiumStatus status, {DateTime? now}) {
  if (!status.isActive) return 'Free version';
  final end = status.expiresAt;
  if (status.hasBillingIssue) return 'Payment problem';
  if (end == null) return status.isTrial ? 'Free trial' : 'Premium is on';
  final today = now ?? DateTime.now();
  // Within a day (e.g. RevenueCat's fast test renewals): say when exactly.
  final date = end.difference(today) < const Duration(days: 1)
      ? '${end.day == today.day ? 'today' : 'tomorrow'} at '
            '${formatTimeOf(end)}'
      : formatDate(end, withYear: !status.isTrial);
  if (status.isTrial) {
    final on = date.startsWith('to') ? '' : 'on ';
    return status.willRenew
        ? 'Free trial until $date'
        : 'Free trial ends $on$date';
  }
  final on = date.startsWith('to') ? '' : 'on ';
  return status.willRenew ? 'Renews $on$date' : 'Ends $on$date';
}

/// "Try Premium free for 3 days": what the app's own trial promises.
class _TrialOffer extends StatelessWidget {
  const _TrialOffer();

  @override
  Widget build(BuildContext context) {
    final tone = Tone.protected;
    Widget line(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: AppSpace.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: tone.foreground),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text(
              text,
              style: AppText.body.copyWith(color: tone.foreground),
            ),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(AppRadius.row),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Try Premium free for $appTrialDays days',
            style: AppText.section.copyWith(color: tone.foreground),
          ),
          line(Icons.credit_card_off_outlined, 'No payment needed'),
          line(Icons.block_outlined, 'Nothing is charged when it ends'),
          line(
            Icons.undo_rounded,
            'Afterwards, choose a plan or keep the free version',
          ),
        ],
      ),
    );
  }
}
