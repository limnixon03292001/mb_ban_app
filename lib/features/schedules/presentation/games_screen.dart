import 'package:material_ui/material_ui.dart';

import '../../../core/formatting/duration_format.dart';
import '../../../core/platform/app_platform.dart';
import '../../../core/ui/app_list_tile.dart';
import '../../../core/ui/app_tokens.dart';
import '../../../core/ui/cards.dart';
import '../../../core/ui/tone.dart';
import '../../app_blocking/presentation/blocking_controller.dart';
import '../../app_blocking/presentation/widgets/strict_mode_lock.dart';
import '../../games/presentation/detected_games_controller.dart';
import '../../installed_apps/domain/installed_app.dart';
import '../../permissions/presentation/permissions_controller.dart';
import '../domain/managed_app.dart';
import '../../subscription/presentation/premium_scope.dart';
import 'rule_editor_screen.dart';
import 'schedules_controller.dart';

/// The Games tab: games found on this phone, as "Blocked" (with Unblock) and
/// "Allowed" (with Block). Every change answers back with Undo. Tap a blocked
/// game to allow it at set times or give it a daily limit.
class GamesScreen extends StatelessWidget {
  const GamesScreen({
    super.key,
    required this.schedules,
    required this.blocking,
    required this.permissions,
    required this.detectedGames,
    required this.onChooseApps,
    required this.onCheckAgain,
  });

  final SchedulesController schedules;
  final BlockingController blocking;
  final PermissionsController permissions;
  final DetectedGamesController detectedGames;

  /// Android: the full app list; iOS: Apple's picker.
  final VoidCallback onChooseApps;
  final Future<void> Function() onCheckAgain;

  Future<void> _block(BuildContext context, InstalledApp game) async {
    final before = blocking.config.blockedPackages;
    if (!await canBlockMore(context, blockedCount: before.length)) return;
    if (!context.mounted) return;
    if (!await _save(before.union({game.packageName}))) return;
    if (!context.mounted) return;
    showChangeToast(
      context,
      '${game.label} is now blocked.',
      onUndo: () => _save(before),
    );
  }

  Future<void> _unblock(BuildContext context, ManagedApp app) async {
    final before = blocking.config.blockedPackages;
    if (!await _save(before.difference({app.packageName}))) return;
    if (!context.mounted) return;
    showChangeToast(
      context,
      '${app.label} is allowed again.',
      onUndo: () async {
        // Unblocking dropped its schedule; put that back too.
        if (await _save(before) && !app.rule.isAlwaysBlocked) {
          await schedules.saveRule(app.packageName, app.rule);
        }
      },
    );
  }

  Future<bool> _save(Set<String> packages) async {
    final saved = await blocking.saveBlockedPackages(packages);
    if (saved) await schedules.load();
    return saved;
  }

  void _edit(BuildContext context, ManagedApp app) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => RuleEditorScreen(app: app, controller: schedules),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([
            schedules,
            blocking,
            detectedGames,
            permissions,
          ]),
          builder: (context, _) {
            final locked = blocking.config.strictModeEnabled;
            return RefreshIndicator(
              onRefresh: onCheckAgain,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.edge,
                  22,
                  AppSpace.edge,
                  AppSpace.edge,
                ),
                children: [
                  _Header(
                    subtitle: _subtitle(),
                    onCheckAgain: isIOS ? null : onCheckAgain,
                  ),
                  if (locked) ...[
                    const SizedBox(height: AppSpace.md),
                    const StrictModeBanner(
                      text:
                          'Games can’t be changed. Unlock in Settings › Parent '
                          'PIN.',
                    ),
                  ],
                  const SizedBox(height: 18),
                  if (isIOS)
                    _IosCard(blocking: blocking, onChooseApps: onChooseApps)
                  else
                    ..._androidContent(context, locked),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  String _subtitle() {
    if (isIOS) return 'Choose games in Apple’s list.';
    final games = detectedGames.games;
    if (games == null) return 'Looking for games on this phone…';
    return switch (games.length) {
      0 => 'We didn’t find any games on this phone.',
      1 => 'We found 1 game on this phone.',
      final n => 'We found $n games on this phone.',
    };
  }

  List<Widget> _androidContent(BuildContext context, bool locked) {
    final overview = schedules.overview;
    final error = schedules.error ?? blocking.error;
    if (overview == null) {
      return [
        const SizedBox(height: AppSpace.xl),
        Center(
          child: error == null
              ? const CircularProgressIndicator()
              : Column(
                  children: [
                    Text(
                      'Could not load your games:\n$error',
                      textAlign: TextAlign.center,
                    ),
                    TextButton(
                      onPressed: schedules.load,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
        ),
      ];
    }
    final allowed = detectedGames.notBlocked(blocking.config.blockedPackages);
    final hasLimits = overview.apps.any(
      (app) => app.rule.dailyLimits.isNotEmpty,
    );
    return [
      if (hasLimits && !overview.usageAccessGranted) ...[
        NoteCard(
          tone: Tone.attention,
          icon: Icons.timer_outlined,
          text:
              'Usage access is off, so daily time limits can’t be counted. '
              'Games with a limit stay blocked until you switch it on in '
              'Settings › Phone permissions.',
        ),
        const SizedBox(height: 18),
      ],
      if (error != null) ...[
        Text(
          error,
          style: AppText.small.copyWith(
            fontSize: 14,
            color: Theme.of(context).colorScheme.error,
          ),
        ),
        const SizedBox(height: AppSpace.sm),
      ],
      _Section(
        title: 'Blocked (${overview.apps.length})',
        icon: Icons.lock_outline,
        color: AppColors.plum,
        empty: 'No games are blocked. Tap Block next to a game below.',
        children: [
          for (final app in overview.apps)
            StrictModeLock(
              locked: locked,
              child: GameRow(
                icon: AppIcon(label: app.label, png: app.icon),
                title: app.label,
                details: _ruleDetails(
                  app,
                  premium: PremiumScope.of(context).isPremium,
                ),
                // Shows first-time parents that a blocked game can be allowed
                // at set times or for a while each day.
                footer: locked
                    ? null
                    : _RuleLink(
                        label: app.rule.isAlwaysBlocked
                            ? 'Set times or a limit'
                            : 'Change times or limit',
                        onTap: () => _edit(context, app),
                      ),
                onTap: locked ? null : () => _edit(context, app),
                trailing: SmallButton(
                  label: 'Unblock',
                  onPressed: locked ? null : () => _unblock(context, app),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 18),
      _Section(
        title: 'Allowed (${allowed.length})',
        icon: Icons.check_rounded,
        color: AppColors.mintInk,
        empty: detectedGames.games == null
            ? 'Looking for games…'
            : 'No other games found on this phone.',
        children: [
          for (final game in allowed)
            StrictModeLock(
              locked: locked,
              child: GameRow(
                icon: AppIcon(label: game.label, png: game.icon),
                title: game.label,
                trailing: SmallButton(
                  label: 'Block',
                  filled: true,
                  onPressed: locked ? null : () => _block(context, game),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: AppSpace.sm),
      Align(
        alignment: Alignment.centerLeft,
        child: StrictModeLock(
          locked: locked,
          child: TextButton.icon(
            onPressed: locked ? null : onChooseApps,
            icon: const Icon(Icons.add),
            label: const Text('Block another app'),
          ),
        ),
      ),
    ];
  }

  /// "Always blocked", or the schedule and today's use.
  /// Without Premium a rule is paused, and the app always blocked.
  static List<String> _ruleDetails(ManagedApp app, {required bool premium}) {
    final rule = app.rule;
    if (rule.isAlwaysBlocked) return const ['Always blocked'];
    if (!premium) {
      return [rule.summary, 'Paused without Premium: always blocked for now'];
    }
    final used = app.usedToday;
    final limit = rule.limitFor(DateTime.now().weekday);
    return [
      rule.summary,
      if (used != null)
        limit == null
            ? 'Used today: ${formatMinutes(used.inMinutes)}'
            : 'Used today: ${formatMinutes(used.inMinutes)} of '
                  '${formatMinutes(limit)}',
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.subtitle, required this.onCheckAgain});

  final String subtitle;
  final Future<void> Function()? onCheckAgain;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('Games', style: AppText.display)),
            if (onCheckAgain != null)
              OutlinedButton.icon(
                onPressed: onCheckAgain,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Check again'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(44, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: const StadiumBorder(),
                  side: const BorderSide(color: AppColors.line),
                  textStyle: AppText.labelSmall,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(subtitle, style: AppText.lead.copyWith(fontSize: 15)),
      ],
    );
  }
}

/// A white card with a coloured heading ("Blocked (3)") and game rows.
class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.icon,
    required this.color,
    required this.empty,
    required this.children,
  });

  final String title;
  final IconData icon;
  final Color color;
  final String empty;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: Row(
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: AppSpace.xs),
                Text(
                  title,
                  style: AppText.labelSmall
                      .weight(FontWeight.w700)
                      .copyWith(fontSize: 15, color: color),
                ),
              ],
            ),
          ),
          if (children.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Text(empty, style: AppText.small.copyWith(fontSize: 14)),
            )
          else
            ...children,
        ],
      ),
    );
  }
}

/// iOS: Apple's picker returns opaque tokens, so there is no list to show.
class _IosCard extends StatelessWidget {
  const _IosCard({required this.blocking, required this.onChooseApps});

  final BlockingController blocking;
  final VoidCallback onChooseApps;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${blocking.config.blockedAppCount} selected',
            style: AppText.section,
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(
            'Apple doesn’t let apps see which apps are installed. Choose games '
            'in Apple’s list; tick “Games” to block all of them, including new '
            'ones.',
            style: AppText.lead.copyWith(fontSize: 15),
          ),
          const SizedBox(height: AppSpace.md),
          FilledButton(
            onPressed: blocking.config.strictModeEnabled ? null : onChooseApps,
            child: const Text('Choose games'),
          ),
        ],
      ),
    );
  }
}

/// "Set times or a limit": a small link under a blocked game, so it is clear
/// that a blocked game can still be allowed at some times or for a while.
class _RuleLink extends StatelessWidget {
  const _RuleLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.small),
    );
    return Material(
      color: AppColors.lilac,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: ConstrainedBox(
          // A comfortable touch target without a tall pill.
          constraints: const BoxConstraints(minHeight: 36),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.schedule_rounded,
                  size: 16,
                  color: AppColors.plum,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    style: AppText.labelSmall.copyWith(color: AppColors.plum),
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppColors.plum,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
