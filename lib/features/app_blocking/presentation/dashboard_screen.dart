import 'package:material_ui/material_ui.dart';

import '../../../core/platform/app_platform.dart';
import '../../../core/ui/app_list_tile.dart';
import '../../../core/ui/app_tokens.dart';
import '../../../core/ui/brand.dart';
import '../../../core/ui/cards.dart';
import '../../../core/ui/pills.dart';
import '../../../core/ui/tone.dart';
import '../../games/presentation/detected_games_controller.dart';
import '../../installed_apps/domain/installed_app.dart';
import '../../permissions/presentation/permission_guide_sheet.dart';
import '../../permissions/presentation/permissions_controller.dart';
import '../../schedules/presentation/schedules_controller.dart';
import '../../settings/presentation/help_screen.dart';
import '../../subscription/domain/premium_status.dart';
import '../../subscription/presentation/paywall_screen.dart';
import '../../subscription/presentation/plan_status_banner.dart';
import '../../subscription/presentation/premium_scope.dart';
import 'blocking_controller.dart';
import 'pause_blocking.dart';
import 'widgets/strict_mode_lock.dart';

/// Home: the status in one sentence, what to do about it, and anything that
/// needs the parent (a permission that went off, a new game).
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.blocking,
    required this.permissions,
    required this.schedules,
    required this.detectedGames,
    required this.onRefresh,
    required this.onManageGames,
    required this.onOpenPermissions,
  });

  final BlockingController blocking;
  final PermissionsController permissions;
  final SchedulesController schedules;
  final DetectedGamesController detectedGames;
  final Future<void> Function() onRefresh;
  final VoidCallback onManageGames;
  final VoidCallback onOpenPermissions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([
            blocking,
            permissions,
            schedules,
            detectedGames,
          ]),
          builder: (context, _) {
            final locked = blocking.config.strictModeEnabled;
            final newGame = isIOS || locked ? null : _newGame();
            final blockedApps = isIOS
                ? const []
                : schedules.overview?.apps ?? const [];
            return RefreshIndicator(
              onRefresh: onRefresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.edge,
                  AppSpace.md,
                  AppSpace.edge,
                  AppSpace.edge,
                ),
                children: [
                  BrandHeader(
                    trailing: RoundIconButton(
                      icon: Icons.help_outline,
                      tooltip: 'Help',
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const HelpScreen(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  _StatusSection(
                    blocking: blocking,
                    permissions: permissions,
                    schedules: schedules,
                    onManageGames: onManageGames,
                    onFix: () => _fix(context),
                  ),
                  for (final error in [blocking.error, permissions.error])
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpace.sm),
                        child: Text(
                          error,
                          style: AppText.small.copyWith(
                            fontSize: 14,
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                  // Free, free trial (with time left) or Premium, at a glance.
                  // The "Premium is off" card says it instead when needed.
                  if (!isIOS &&
                      !_PremiumOffCard.isNeeded(
                        context,
                        blocking,
                        schedules,
                      )) ...[
                    const SizedBox(height: 22),
                    const PlanStatusBanner(),
                  ],
                  if (_PremiumOffCard.isNeeded(
                    context,
                    blocking,
                    schedules,
                  )) ...[
                    const SizedBox(height: 22),
                    _PremiumOffCard(blocking: blocking, schedules: schedules),
                  ],
                  if (newGame != null) ...[
                    const SizedBox(height: 22),
                    _NewGameCard(game: newGame, blocking: blocking),
                  ],
                  if (blockedApps.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    _BlockedGamesCard(
                      schedules: schedules,
                      onSeeAll: onManageGames,
                    ),
                  ],
                  const SizedBox(height: 22),
                  _PermissionsRow(
                    permissions: permissions,
                    onTap: onOpenPermissions,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// A game on this phone the parent hasn't blocked or allowed yet.
  InstalledApp? _newGame() {
    final config = blocking.config;
    return detectedGames
        .notBlocked(config.blockedPackages)
        .where((g) => !config.allowedGameSuggestions.contains(g.packageName))
        .firstOrNull;
  }

  /// "Fix it now": straight to the guide for the permission that is off.
  void _fix(BuildContext context) {
    if (isIOS) {
      onOpenPermissions();
      return;
    }
    showPermissionGuide(
      context,
      permission: PhonePermission.closeGames,
      controller: permissions,
    );
  }
}

class _StatusSection extends StatelessWidget {
  const _StatusSection({
    required this.blocking,
    required this.permissions,
    required this.schedules,
    required this.onManageGames,
    required this.onFix,
  });

  final BlockingController blocking;
  final PermissionsController permissions;
  final SchedulesController schedules;
  final VoidCallback onManageGames;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final config = blocking.config;
    final locked = config.strictModeEnabled;
    final count = config.blockedAppCount;

    final Tone tone;
    final String pill, headline, explanation;
    final Widget actions;
    if (!config.protectionEnabled) {
      tone = Tone.paused;
      pill = 'Blocking is paused';
      headline = 'Games aren’t being blocked right now.';
      explanation = 'Games open normally until you turn blocking back on.';
      actions = FilledButton(
        onPressed: blocking.isBusy
            ? null
            : () => togglePause(context, blocking),
        child: const Text('Turn blocking back on'),
      );
    } else if (!permissions.status.canBlock) {
      tone = Tone.attention;
      pill = 'Needs your attention';
      headline = 'Games aren’t being blocked right now.';
      explanation = isIOS
          ? 'Screen Time access isn’t approved yet. A parent needs to '
                'approve it.'
          : 'A phone permission is switched off, often after a phone update. '
                'Fixing it takes about a minute.';
      actions = FilledButton(onPressed: onFix, child: const Text('Fix it now'));
    } else if (count == 0) {
      tone = Tone.protected;
      pill = 'Protection is on';
      headline = 'No games are blocked yet.';
      explanation = isIOS
          ? 'Choose the games to block in Apple’s list.'
          : 'Choose the games to block. We’ll list the ones on this phone.';
      actions = StrictModeLock(
        locked: locked,
        child: FilledButton(
          onPressed: locked ? null : onManageGames,
          child: const Text('Choose games'),
        ),
      );
    } else {
      tone = Tone.protected;
      pill = 'Protection is on';
      headline = _blockedSentence(count);
      explanation = [
        'If your child opens one, it closes and a friendly screen asks them '
            'to take a break.',
        if (config.scheduledAppCount > 0) 'Some are allowed at set times.',
      ].join(' ');
      actions = ButtonPair(
        first: FilledButton(
          onPressed: onManageGames,
          child: const Text('Manage games'),
        ),
        second: StrictModeLock(
          locked: locked,
          child: OutlinedButton.icon(
            onPressed: locked || blocking.isBusy
                ? null
                : () => togglePause(context, blocking),
            icon: const Icon(Icons.timer_outlined, size: 18),
            label: const Text('Pause blocking'),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: StatusPill(pill, tone: tone),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(headline, style: AppText.display),
        const SizedBox(height: AppSpace.sm),
        Text(explanation, style: AppText.lead),
        const SizedBox(height: 18),
        actions,
      ],
    );
  }

  /// "Roblox and 2 other games are blocked on this phone."
  String _blockedSentence(int count) {
    if (isIOS) {
      return count == 1
          ? '1 game or category is blocked.'
          : '$count games and categories are blocked.';
    }
    final names = [for (final app in schedules.overview?.apps ?? []) app.label];
    if (names.isEmpty) {
      return count == 1
          ? '1 game is blocked on this phone.'
          : '$count games are blocked on this phone.';
    }
    return switch (names.length) {
      1 => '${names[0]} is blocked on this phone.',
      2 => '${names[0]} and ${names[1]} are blocked on this phone.',
      final n =>
        '${names[0]} and ${n - 1} other games are blocked on this '
            'phone.',
    };
  }
}

/// "New game found": block it, or allow it (and stop asking).
class _NewGameCard extends StatelessWidget {
  const _NewGameCard({required this.game, required this.blocking});

  final InstalledApp game;
  final BlockingController blocking;

  Future<void> _block(BuildContext context) async {
    final before = blocking.config.blockedPackages;
    if (!await canBlockMore(context, blockedCount: before.length)) return;
    if (!context.mounted) return;
    final saved = await blocking.saveBlockedPackages(
      before.union({game.packageName}),
    );
    if (!saved || !context.mounted) return;
    showChangeToast(
      context,
      '${game.label} is now blocked.',
      onUndo: () => blocking.saveBlockedPackages(before),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppIcon(label: game.label, png: game.icon, size: 48),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Game found on this phone',
                      style: AppText.smallStrong,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      game.label,
                      style: AppText.section.copyWith(fontSize: 18),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            'Do you want to block it? You can change this later in Games.',
            style: AppText.lead.copyWith(fontSize: 15, height: 1.45),
          ),
          const SizedBox(height: AppSpace.md),
          ButtonPair(
            first: FilledButton(
              onPressed: blocking.isBusy ? null : () => _block(context),
              style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
              child: Text(
                'Block ${game.label}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            second: OutlinedButton(
              onPressed: blocking.isBusy
                  ? null
                  : () => blocking.allowGameSuggestion(game.packageName),
              style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
              child: const Text('Allow it'),
            ),
          ),
        ],
      ),
    );
  }
}

class _BlockedGamesCard extends StatelessWidget {
  const _BlockedGamesCard({required this.schedules, required this.onSeeAll});

  final SchedulesController schedules;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final apps = schedules.overview?.apps ?? const [];
    return AppCard(
      padding: const EdgeInsets.only(top: 6, bottom: AppSpace.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 8, 0),
            child: Row(
              children: [
                Expanded(child: Text('Blocked games', style: AppText.section)),
                TextButton(onPressed: onSeeAll, child: const Text('See all')),
              ],
            ),
          ),
          for (final app in apps.take(3))
            GameRow(
              icon: AppIcon(label: app.label, png: app.icon),
              title: app.label,
              details: [
                app.rule.isAlwaysBlocked
                    ? 'Always blocked'
                    : PremiumScope.of(context).isPremium
                    ? 'Allowed at set times'
                    : 'Paused: always blocked for now',
              ],
              onTap: onSeeAll,
              trailing: const Icon(
                Icons.lock_outline,
                size: 20,
                color: AppColors.plum,
                semanticLabel: 'Blocked',
              ),
            ),
        ],
      ),
    );
  }
}

class _PermissionsRow extends StatelessWidget {
  const _PermissionsRow({required this.permissions, required this.onTap});

  final PermissionsController permissions;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = permissions.status;
    final String subtitle;
    final bool ok;
    if (isIOS) {
      ok = status.granted;
      subtitle = ok ? 'Screen Time access is approved' : 'Needs your approval';
    } else {
      final off = PhonePermission.values.where((p) => !p.isOn(status)).length;
      ok = off == 0;
      subtitle = switch (off) {
        0 => 'All are switched on',
        1 => '1 needs your attention',
        _ => '$off need your attention',
      };
    }
    final tone = ok ? Tone.protected : Tone.attention;
    return AppCard(
      radius: AppRadius.row,
      child: NavRow(
        title: 'Phone permissions',
        subtitle: subtitle,
        onTap: onTap,
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: tone.background,
            shape: BoxShape.circle,
          ),
          child: Icon(
            ok ? Icons.check_rounded : Icons.priority_high_rounded,
            size: 20,
            color: tone.foreground,
          ),
        ),
      ),
    );
  }
}

/// Premium is off, but the setup still has Premium things: more than the free
/// number of blocked apps, or set times and limits. Says what that means (all
/// still blocked, nothing let through) and how to get them back.
class _PremiumOffCard extends StatelessWidget {
  const _PremiumOffCard({required this.blocking, required this.schedules});

  final BlockingController blocking;
  final SchedulesController schedules;

  static bool _hasPausedRules(SchedulesController schedules) =>
      (schedules.overview?.apps ?? const []).any(
        (app) => !app.rule.isAlwaysBlocked,
      );

  static bool isNeeded(
    BuildContext context,
    BlockingController blocking,
    SchedulesController schedules,
  ) {
    final premium = PremiumScope.of(context);
    if (premium.isPremium || !premium.canBuy) return false;
    return blocking.config.blockedAppCount > freeBlockedAppLimit ||
        _hasPausedRules(schedules);
  }

  @override
  Widget build(BuildContext context) {
    final count = blocking.config.blockedAppCount;
    final overLimit = count > freeBlockedAppLimit;
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const StatusPill('Premium is off', tone: Tone.paused),
          const SizedBox(height: AppSpace.sm),
          Text(
            [
              if (overLimit)
                'Your $count blocked apps stay blocked. To block another, '
                    'keep $freeBlockedAppLimit or get Premium.',
              if (_hasPausedRules(schedules))
                'Set times and limits are paused, so those games are always '
                    'blocked for now.',
            ].join(' '),
            style: AppText.body,
          ),
          const SizedBox(height: AppSpace.md),
          FilledButton(
            onPressed: () => showPaywall(context, PaywallReason.general),
            child: const Text('See Premium plans'),
          ),
        ],
      ),
    );
  }
}
