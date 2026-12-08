import 'package:material_ui/material_ui.dart';

import '../../../core/formatting/duration_format.dart';
import '../../app_blocking/presentation/blocking_controller.dart';
import '../../permissions/presentation/permissions_controller.dart';
import '../data/schedules_repository.dart';
import '../domain/managed_app.dart';
import 'rule_editor_screen.dart';
import 'schedules_controller.dart';

/// The selected apps with their rules and today's screen time (Android).
class SchedulesScreen extends StatefulWidget {
  const SchedulesScreen({
    super.key,
    required this.repository,
    required this.blockingController,
    required this.permissionsController,
  });

  final SchedulesRepository repository;
  final BlockingController blockingController;
  final PermissionsController permissionsController;

  @override
  State<SchedulesScreen> createState() => _SchedulesScreenState();
}

class _SchedulesScreenState extends State<SchedulesScreen> {
  late final SchedulesController _controller = SchedulesController(
    widget.repository,
  );

  // Usage access is granted in Settings, and usage grows while we're away.
  late final AppLifecycleListener _lifecycleListener = AppLifecycleListener(
    onResume: _controller.load,
  );

  @override
  void initState() {
    super.initState();
    _lifecycleListener; // Initialise the lazy listener.
    _controller.load();
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _edit(ManagedApp app) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => RuleEditorScreen(app: app, controller: _controller),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final locked = widget.blockingController.config.strictModeEnabled;
    return Scaffold(
      appBar: AppBar(title: const Text('Schedules & time limits')),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final overview = _controller.overview;
          final error = _controller.error;
          if (_controller.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (overview == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Could not load the schedules:\n$error'),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _controller.load,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Each selected app is blocked, except at the times its rule '
                'allows. A daily limit counts how long the app was open today.',
              ),
              if (locked)
                const Card(
                  child: ListTile(
                    leading: Icon(Icons.lock),
                    title: Text('Locked by Strict mode'),
                    subtitle: Text(
                      'Unlock Strict mode with the parent PIN to change rules.',
                    ),
                  ),
                ),
              if (!overview.usageAccessGranted)
                _UsageAccessCard(
                  onOpenSettings:
                      widget.permissionsController.openUsageAccessSettings,
                ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (overview.apps.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Text(
                    'No apps selected yet. Choose them under "Blocked '
                    'applications" first.',
                  ),
                ),
              for (final app in overview.apps)
                _ManagedAppTile(
                  app: app,
                  onTap: locked ? null : () => _edit(app),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _UsageAccessCard extends StatelessWidget {
  const _UsageAccessCard({required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.orange.withValues(alpha: 0.15),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Usage access is off. Daily limits can\'t be measured, so apps '
              'with a limit stay blocked. An app that is open when its allowed '
              'time ends is not closed until it is opened again.',
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: onOpenSettings,
              child: const Text('Open Usage access settings'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ManagedAppTile extends StatelessWidget {
  const _ManagedAppTile({required this.app, required this.onTap});

  final ManagedApp app;

  /// Null while locked by Strict mode.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final icon = app.icon;
    final rule = app.rule;
    final used = app.usedToday;
    final limit = rule.limitFor(DateTime.now().weekday);
    final usageLine = used == null || rule.isAlwaysBlocked
        ? null
        : limit == null
        ? 'Used today: ${formatMinutes(used.inMinutes)}'
        : 'Used today: ${formatMinutes(used.inMinutes)} of '
              '${formatMinutes(limit)}';
    return ListTile(
      enabled: onTap != null,
      leading: icon == null
          ? const Icon(Icons.android, size: 40)
          : Image.memory(icon, width: 40, height: 40, gaplessPlayback: true),
      title: Text(app.label),
      subtitle: Text(
        usageLine == null ? rule.summary : '${rule.summary}\n$usageLine',
      ),
      isThreeLine: usageLine != null,
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
