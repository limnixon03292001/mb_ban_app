import 'package:material_ui/material_ui.dart';

import '../../../core/platform/app_platform.dart';
import '../../../core/ui/app_list_tile.dart';
import '../../../core/ui/app_tokens.dart';
import '../../../core/ui/cards.dart';
import '../../../core/ui/pills.dart';
import '../../../core/ui/tone.dart';
import '../../app_blocking/presentation/blocking_controller.dart';
import '../../permissions/presentation/permission_guide_sheet.dart';
import '../../subscription/presentation/paywall_screen.dart';
import '../../subscription/presentation/premium_scope.dart';
import '../../permissions/presentation/permissions_controller.dart';
import '../../settings/presentation/parent_pin_screen.dart';

enum _Step { permissions, games, pin }

/// The setup guide: phone permissions, then games to block, then an optional
/// parent PIN. Shown once after the introduction, and again from Settings.
///
/// The order matters: Strict mode (the PIN) needs the accessibility service
/// running and locks the games list, so it comes last.
class SetupScreen extends StatefulWidget {
  const SetupScreen({
    super.key,
    required this.blocking,
    required this.permissions,
    required this.onChooseGames,
    required this.onFinished,
    this.firstRun = false,
  });

  final BlockingController blocking;
  final PermissionsController permissions;

  /// Opens the game chooser (Android) or Apple's picker (iOS).
  final Future<void> Function() onChooseGames;
  final VoidCallback onFinished;

  /// First launch: finishing also switches blocking on and is remembered.
  final bool firstRun;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  // Permissions are granted in phone settings: re-check on return.
  late final AppLifecycleListener _lifecycleListener = AppLifecycleListener(
    onResume: _refresh,
  );
  bool _pinSkipped = false;
  bool _finishing = false;

  /// A step the parent opened by tapping it; otherwise the first unfinished.
  _Step? _opened;

  @override
  void initState() {
    super.initState();
    _lifecycleListener; // Initialise the lazy listener.
    // After the first frame: loading notifies listeners, which must not
    // happen while widgets (e.g. the previous onboarding screen) are building.
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  Future<void> _refresh() =>
      Future.wait([widget.blocking.load(), widget.permissions.refresh()]);

  bool _isDone(_Step step) => switch (step) {
    // Android: both, so setup doesn't move on before Usage access, which
    // time limits and the parent PIN on the block screen need.
    _Step.permissions =>
      isIOS
          ? widget.permissions.status.canBlock
          : PhonePermission.values.every(
              (p) => p.isOn(widget.permissions.status),
            ),
    _Step.games => widget.blocking.config.blockedAppCount > 0,
    _Step.pin => widget.blocking.config.strictModeEnabled || _pinSkipped,
  };

  _Step? get _firstUnfinished =>
      _Step.values.where((step) => !_isDone(step)).firstOrNull;

  Future<void> _finish() async {
    setState(() => _finishing = true);
    final blocking = widget.blocking;
    if (widget.firstRun) {
      // New installs start with blocking off; setup is where it starts.
      if (!blocking.config.protectionEnabled) {
        await blocking.setProtectionEnabled(true);
      }
      await blocking.setOnboardingCompleted(true);
    }
    if (!mounted) return;
    // One soft offer at the end of the first setup; "Not now" just continues.
    final premium = PremiumScope.read(context);
    if (widget.firstRun && !isIOS && premium.canBuy && !premium.isPremium) {
      await showPaywall(context, PaywallReason.general);
      if (!mounted) return;
    }
    setState(() => _finishing = false);
    widget.onFinished();
  }

  Future<void> _openPin() => _thenAdvance(
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ParentPinScreen(blocking: widget.blocking),
      ),
    ),
  );

  /// After a step's action (a guide, the game chooser, the PIN screen), move
  /// on to the next unfinished step, even if the parent opened this one.
  Future<void> _thenAdvance(Future<void> action) async {
    await action;
    if (mounted) setState(() => _opened = null);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.blocking, widget.permissions]),
      builder: (context, _) {
        final current = _opened ?? _firstUnfinished;
        final allDone = _firstUnfinished == null;
        return Scaffold(
          appBar: widget.firstRun ? null : AppBar(title: const Text('Setup')),
          body: SafeArea(
            bottom: false,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                AppSpace.edge,
                widget.firstRun ? 28 : AppSpace.xxs,
                AppSpace.edge,
                AppSpace.edge,
              ),
              children: [
                _ProgressBar(
                  states: [
                    for (final step in _Step.values)
                      _isDone(step)
                          ? _Segment.done
                          : step == current
                          ? _Segment.current
                          : _Segment.todo,
                  ],
                ),
                const SizedBox(height: AppSpace.md),
                Text(
                  'Let’s set up protection on this phone.',
                  style: AppText.headline,
                ),
                const SizedBox(height: 10),
                Text(
                  'Three steps, about 3 minutes. You can stop and come back '
                  'any time.',
                  style: AppText.lead,
                ),
                const SizedBox(height: AppSpace.lg),
                for (final (i, step) in _Step.values.indexed) ...[
                  _StepCard(
                    number: i + 1,
                    title: _title(step),
                    summary: _summary(step),
                    done: _isDone(step),
                    expanded: step == current,
                    onTap: () => setState(() => _opened = step),
                    child: _content(step),
                  ),
                  const SizedBox(height: AppSpace.sm),
                ],
                if (widget.blocking.error case final error?)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.xs),
                    child: Text(
                      error,
                      style: AppText.small.copyWith(
                        fontSize: 14,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                Center(
                  child: TextButton.icon(
                    onPressed: () => _showWhy(context),
                    icon: const Icon(Icons.help_outline, size: 20),
                    label: const Text('Why does the app need these?'),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.md),
            child: SafeArea(
              minimum: const EdgeInsets.fromLTRB(
                AppSpace.edge,
                AppSpace.xs,
                AppSpace.edge,
                AppSpace.md,
              ),
              child: allDone
                  ? FilledButton(
                      onPressed: _finishing ? null : _finish,
                      child: Text(widget.firstRun ? 'Go to the app' : 'Done'),
                    )
                  : OutlinedButton(
                      onPressed: _finishing ? null : _finish,
                      child: const Text('I’ll finish this later'),
                    ),
            ),
          ),
        );
      },
    );
  }

  String _title(_Step step) => switch (step) {
    _Step.permissions =>
      isIOS ? 'Allow Screen Time access' : 'Switch on phone permissions',
    _Step.games => 'Choose games to block',
    _Step.pin => 'Set a parent PIN (optional)',
  };

  /// The line under a collapsed step.
  String _summary(_Step step) => switch (step) {
    _Step.permissions => 'So the app can close blocked games',
    _Step.games when _isDone(step) =>
      '${widget.blocking.config.blockedAppCount} blocked',
    _Step.games => 'We’ll list the games on this phone',
    _Step.pin when widget.blocking.config.strictModeEnabled => 'PIN is on',
    _Step.pin when _pinSkipped => 'Skipped. You can do this in Settings.',
    _Step.pin => 'Only you can change settings',
  };

  Widget _content(_Step step) => switch (step) {
    _Step.permissions => _permissionsContent(),
    _Step.games => _gamesContent(),
    _Step.pin => _pinContent(),
  };

  Widget _permissionsContent() {
    if (isIOS) {
      final approved = widget.permissions.status.granted;
      return _StepBody(
        description:
            'Apple’s Screen Time does the blocking. A parent approves with '
            'their own Apple Account.',
        children: [
          _PermissionRow(
            title: 'Block the games you choose',
            subtitle: 'Called “Screen Time” on iPhone',
            on: approved,
            onTurnOn: widget.permissions.requestScreenTimeAccess,
            primary: true,
          ),
        ],
      );
    }
    final status = widget.permissions.status;
    return _StepBody(
      description:
          'Android asks you to allow these yourself. The app only checks '
          'which app is open. It doesn’t read messages or photos.',
      children: [
        for (final permission in PhonePermission.values)
          _PermissionRow(
            title: permission.title,
            subtitle: permission.subtitle,
            on: permission.isOn(status),
            primary: permission == PhonePermission.closeGames,
            onTurnOn: () => _thenAdvance(
              showPermissionGuide(
                context,
                permission: permission,
                controller: widget.permissions,
              ),
            ),
          ),
      ],
    );
  }

  Widget _gamesContent() {
    final locked = widget.blocking.config.strictModeEnabled;
    return _StepBody(
      description:
          'We’ll show the games on this phone. You choose which ones to '
          'block, and you can change this any time.',
      children: [
        const SizedBox(height: AppSpace.xs),
        FilledButton(
          onPressed: locked ? null : () => _thenAdvance(widget.onChooseGames()),
          child: Text(_isDone(_Step.games) ? 'Change games' : 'Choose games'),
        ),
      ],
    );
  }

  Widget _pinContent() {
    final on = widget.blocking.config.strictModeEnabled;
    return _StepBody(
      description:
          'A PIN stops your child from switching blocking off or removing the '
          'app. You can also do this later in Settings.',
      children: [
        const SizedBox(height: AppSpace.xs),
        FilledButton(
          onPressed: _openPin,
          child: Text(on ? 'Parent PIN settings' : 'Set a parent PIN'),
        ),
        if (!on && !_pinSkipped)
          TextButton(
            onPressed: () => setState(() {
              _pinSkipped = true;
              _opened = null;
            }),
            child: const Text('Skip for now'),
          ),
      ],
    );
  }

  void _showWhy(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => SafeArea(
      top: false,
      left: false,
      right: false,
      bottom: true,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.edge,
          0,
          AppSpace.edge,
          AppSpace.edge,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Why the app needs these', style: AppText.title),
            const SizedBox(height: AppSpace.md),
            for (final (title, text) in [
              (
                'To notice a blocked game',
                'The app has to know which app is open to close a blocked game '
                    'and show the break screen. It never reads what is on the '
                    'screen, messages or photos.',
              ),
              (
                'To count game time',
                'For daily time limits, Android’s own record of how long each '
                    'app was open today is used. It stays on this phone.',
              ),
              (
                'Nothing leaves this phone',
                'There is no account and no server. Your settings and the list '
                    'of apps stay here.',
              ),
            ]) ...[
              Text(title, style: AppText.label),
              const SizedBox(height: AppSpace.xxs),
              Text(
                text,
                style: AppText.body.copyWith(
                  fontSize: 15,
                  height: 1.5,
                  color: AppColors.body,
                ),
              ),
              const SizedBox(height: AppSpace.md),
            ],
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Got it'),
            ),
          ],
        ),
      ),
    ),
  );
}

enum _Segment { done, current, todo }

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.states});

  final List<_Segment> states;

  @override
  Widget build(BuildContext context) {
    final done = states.where((s) => s == _Segment.done).length;
    return Semantics(
      label: '$done of ${states.length} steps done',
      child: Row(
        children: [
          for (final (i, state) in states.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  color: switch (state) {
                    _Segment.done => AppColors.mintDot,
                    _Segment.current => AppColors.plum,
                    _Segment.todo => AppColors.track,
                  },
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A step: open (plum outline, its actions) or closed (one line, tap to open).
class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.number,
    required this.title,
    required this.summary,
    required this.done,
    required this.expanded,
    required this.onTap,
    required this.child,
  });

  final int number;
  final String title;
  final String summary;
  final bool done;
  final bool expanded;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (expanded) {
      return AppCard(
        radius: 22,
        borderColor: AppColors.plum,
        borderWidth: 2,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                StepNumber(number: number, done: done, current: !done),
                const SizedBox(width: 14),
                Expanded(child: Text(title, style: AppText.section)),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      );
    }
    final card = AppCard(
      radius: AppRadius.row,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            children: [
              StepNumber(number: number, done: done),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.label),
                    const SizedBox(height: 2),
                    Text(
                      done ? 'Done · $summary' : summary,
                      style: done
                          ? AppText.smallStrong.copyWith(
                              color: AppColors.mintInk,
                            )
                          : AppText.small,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return done ? card : Opacity(opacity: 0.8, child: card);
  }
}

class _StepBody extends StatelessWidget {
  const _StepBody({required this.description, required this.children});

  final String description;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          description,
          style: AppText.body.copyWith(
            fontSize: 14,
            height: 1.45,
            color: AppColors.body,
          ),
        ),
        const SizedBox(height: AppSpace.xs),
        ...children,
      ],
    );
  }
}

/// "Close a blocked game · Called “Accessibility” in Android · [Turn on]".
class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.title,
    required this.subtitle,
    required this.on,
    required this.onTurnOn,
    this.primary = false,
  });

  final String title;
  final String subtitle;
  final bool on;
  final VoidCallback onTurnOn;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.label.copyWith(fontSize: 15)),
                const SizedBox(height: 2),
                Text(subtitle, style: AppText.small),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          if (on)
            const StatusChip('On', tone: Tone.protected)
          else
            SmallButton(label: 'Turn on', filled: primary, onPressed: onTurnOn),
        ],
      ),
    );
  }
}
