import 'package:material_ui/material_ui.dart';

import '../../../core/formatting/date_format.dart';
import '../../../core/formatting/duration_format.dart';
import '../../../core/platform/app_platform.dart';
import '../../../core/ui/app_tokens.dart';
import '../../../core/ui/cards.dart';
import '../../../core/ui/pills.dart';
import '../../../core/ui/tone.dart';
import '../../app_blocking/domain/blocking_config.dart';
import '../../app_blocking/presentation/blocking_controller.dart';
import '../../app_blocking/presentation/pause_blocking.dart';
import '../../app_blocking/presentation/widgets/strict_mode_lock.dart';
import '../../permissions/presentation/permissions_controller.dart';
import '../../subscription/domain/app_trial.dart';
import '../../subscription/domain/premium_status.dart';
import '../../subscription/presentation/paywall_screen.dart';
import '../../subscription/presentation/premium_scope.dart';
import '../../subscription/presentation/premium_screen.dart';
import 'child_screen_preview.dart';
import 'help_screen.dart';
import 'parent_pin_screen.dart';

/// The Settings tab: protection, this phone, help and about.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.blocking,
    required this.permissions,
    required this.onOpenPermissions,
    required this.onRunSetup,
  });

  final BlockingController blocking;
  final PermissionsController permissions;
  final VoidCallback onOpenPermissions;
  final VoidCallback onRunSetup;

  void _push(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([blocking, permissions]),
          builder: (context, _) {
            final config = blocking.config;
            final locked = config.strictModeEnabled;
            final paused = !config.protectionEnabled;
            final canBlock = permissions.status.canBlock;
            return ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.edge,
                22,
                AppSpace.edge,
                AppSpace.edge,
              ),
              children: [
                Text('Settings', style: AppText.display),
                const SizedBox(height: 18),
                // Premium is Android-only for now (iOS is on hold).
                if (!isIOS) ...[
                  _PremiumRow(blocking: blocking),
                  const SizedBox(height: AppSpace.lg),
                ],
                const GroupLabel('Protection'),
                RowGroup(
                  children: [
                    NavRow(
                      title: 'Parent PIN',
                      subtitle: 'Needed to change settings',
                      trailing: StatusChip(
                        locked ? 'On' : 'Off',
                        tone: locked ? Tone.protected : Tone.paused,
                      ),
                      onTap: () =>
                          _push(context, ParentPinScreen(blocking: blocking)),
                    ),
                    StrictModeLock(
                      locked: locked,
                      child: NavRow(
                        title: 'Pause blocking',
                        subtitle: locked
                            ? 'Locked by Strict mode'
                            : 'Let games open until you turn it back on',
                        trailing: StatusChip(
                          paused ? 'Paused' : 'Off',
                          tone: paused ? Tone.attention : Tone.paused,
                        ),
                        showChevron: false,
                        onTap: locked || blocking.isBusy
                            ? null
                            : () => togglePause(context, blocking),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.lg),
                const GroupLabel('This phone'),
                RowGroup(
                  children: [
                    NavRow(
                      title: 'Phone permissions',
                      subtitle: 'What the app needs to work',
                      trailing: canBlock
                          ? const StatusChip('All set', tone: Tone.protected)
                          : const StatusChip('Needs you', tone: Tone.attention),
                      onTap: onOpenPermissions,
                    ),
                    if (!isIOS)
                      NavRow(
                        title: 'What your child sees',
                        subtitle: 'The screen on a blocked game',
                        onTap: () => _push(context, const ChildScreenPreview()),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpace.lg),
                const GroupLabel('Help'),
                RowGroup(
                  children: [
                    NavRow(title: 'Run setup again', onTap: onRunSetup),
                    NavRow(
                      title: 'Questions and answers',
                      onTap: () => _push(context, const HelpScreen()),
                    ),
                  ],
                ),
                // iOS doesn't tell apps when its shield blocks something.
                if (!isIOS) ...[
                  const SizedBox(height: AppSpace.lg),
                  const GroupLabel('About'),
                  RowGroup(children: [_BlockLog(config: config)]),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Evidence for testing: what the native service actually blocked.
class _BlockLog extends StatelessWidget {
  const _BlockLog({required this.config});

  final BlockingConfig config;

  @override
  Widget build(BuildContext context) {
    final lastAt = config.lastBlockedAt;
    return NavRow(
      title: 'Blocks recorded: ${config.blockCount}',
      subtitle: lastAt == null
          ? 'Nothing blocked yet'
          : 'Last: ${config.lastBlockedPackage} at ${_formatTime(lastAt)}',
    );
  }

  /// "8 Dec 2026, 10:30 AM".
  static String _formatTime(DateTime time) =>
      '${formatDate(time, withYear: true)}, ${formatTimeOf(time)}';
}

/// Settings › Premium, with the plan state at a glance.
class _PremiumRow extends StatelessWidget {
  const _PremiumRow({required this.blocking});

  final BlockingController blocking;

  @override
  Widget build(BuildContext context) {
    final premium = PremiumScope.of(context);
    final status = premium.status;
    return RowGroup(
      children: [
        NavRow(
          title: 'Premium',
          subtitle: switch (status) {
            PremiumStatus(isActive: true, isTrial: true, :final expiresAt?) =>
              '${formatTimeLeft(expiresAt.difference(DateTime.now()))} left',
            PremiumStatus(isActive: true) => switch (premium.paidPeriod) {
              final plan? => '${planTitle(plan)} · ${describePremium(status)}',
              null => describePremium(status),
            },
            _ when premium.canStartTrial =>
              'Try it free for $appTrialDays days, no payment',
            _ => 'More apps, set times and daily limits',
          },
          trailing: StatusChip(
            premiumLabel(status),
            tone: status.isActive
                ? Tone.protected
                : status.hasBillingIssue
                ? Tone.attention
                : Tone.brand,
          ),
          onTap: () {
            // Show the latest status (a renewal or an end may have happened).
            premium.refresh();
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => PremiumScreen(blocking: blocking),
              ),
            );
          },
        ),
      ],
    );
  }
}
