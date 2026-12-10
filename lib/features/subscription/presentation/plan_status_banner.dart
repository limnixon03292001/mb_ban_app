import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/formatting/date_format.dart';
import '../../../core/formatting/duration_format.dart';
import '../../../core/ui/app_tokens.dart';
import '../../../core/ui/tone.dart';
import '../domain/app_trial.dart';
import '../domain/premium_status.dart';
import 'paywall_screen.dart';
import 'premium_controller.dart';
import 'premium_scope.dart';

/// Which plan this phone is on, at a glance: Free, the free trial (with the
/// time left, counting down) or Premium. On Home and in Settings › Premium.
class PlanStatusBanner extends StatefulWidget {
  const PlanStatusBanner({super.key, this.showActions = true});

  /// "Try it free" / "Choose a plan" buttons. Off where the screen has its own.
  final bool showActions;

  @override
  State<PlanStatusBanner> createState() => _PlanStatusBannerState();
}

class _PlanStatusBannerState extends State<PlanStatusBanner> {
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  /// A running trial counts down every minute; nothing else needs a timer.
  void _keepTicking(bool trial) {
    if (!trial) {
      _tick?.cancel();
      _tick = null;
    } else {
      _tick ??= Timer.periodic(
        const Duration(seconds: 30),
        (_) => setState(() {}),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final premium = PremiumScope.of(context);
    final status = premium.status;
    final trial = status.isActive && status.isTrial;
    _keepTicking(trial);
    if (trial) return _trial(context, premium, status);
    if (status.isActive) return _premium(premium, status);
    return _free(context, premium);
  }

  Widget _free(BuildContext context, PremiumController premium) {
    final canTry = premium.canStartTrial;
    return _Frame(
      tone: Tone.brand,
      icon: Icons.lock_open_rounded,
      title: 'Free plan',
      subtitle: canTry
          ? 'Try Premium free for $appTrialDays days. No payment needed.'
          : 'Up to $freeBlockedAppLimit blocked apps. Set times and limits '
                'need Premium.',
      action: widget.showActions
          ? _Action(
              label: canTry ? 'Try it free' : 'See plans',
              onTap: () => showPaywall(context, PaywallReason.general),
            )
          : null,
    );
  }

  Widget _trial(
    BuildContext context,
    PremiumController premium,
    PremiumStatus status,
  ) {
    final end = status.expiresAt!;
    final left = end.difference(DateTime.now());
    final total = appTrialLength;
    final used = 1 - (left.inSeconds / total.inSeconds).clamp(0.0, 1.0);
    return _Frame(
      tone: Tone.protected,
      icon: Icons.hourglass_bottom_rounded,
      title: 'Free trial · ${formatTimeLeft(left)} left',
      subtitle:
          'Ends ${formatDate(end)}, ${formatTimeOf(end)}. Nothing is charged '
          'when it ends.',
      progress: used,
      action: widget.showActions
          ? _Action(
              label: 'Choose a plan',
              onTap: () => showPaywall(context, PaywallReason.general),
            )
          : null,
    );
  }

  /// "Premium · Yearly", like "Free trial · 2 days left" above.
  Widget _premium(PremiumController premium, PremiumStatus status) {
    final plan = premium.paidPeriod;
    return _Frame(
      tone: Tone.protected,
      icon: Icons.verified_rounded,
      title: plan == null ? 'Premium' : 'Premium · ${planTitle(plan)}',
      subtitle: describePremium(status),
    );
  }
}

class _Action {
  const _Action({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;
}

class _Frame extends StatelessWidget {
  const _Frame({
    required this.tone,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.progress,
    this.action,
  });

  final Tone tone;
  final IconData icon;
  final String title;
  final String subtitle;

  /// How much of the trial has passed, 0–1.
  final double? progress;
  final _Action? action;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(
          color: tone.background,
          borderRadius: BorderRadius.circular(AppRadius.row),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: tone.foreground, size: 24),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppText.label.copyWith(color: tone.foreground),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: AppText.body.copyWith(
                          fontSize: 14,
                          height: 20 / 14,
                          color: tone.foreground,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (progress case final progress?) ...[
              const SizedBox(height: AppSpace.sm),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  color: tone.dot,
                  backgroundColor: AppColors.surface,
                ),
              ),
            ],
            if (action case final action?) ...[
              const SizedBox(height: AppSpace.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonal(
                  onPressed: action.onTap,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.surface,
                    foregroundColor: tone.foreground,
                    minimumSize: const Size(0, 40),
                  ),
                  child: Text(action.label),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
