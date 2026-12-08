import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../permissions/presentation/permissions_controller.dart';
import '../domain/blocking_config.dart';
import 'blocking_controller.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.blockingController,
    required this.permissionsController,
  });

  final BlockingController blockingController;
  final PermissionsController permissionsController;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Permissions and block statistics change outside our app (system Settings,
  // the accessibility service), so reload whenever the user comes back.
  late final AppLifecycleListener _lifecycleListener = AppLifecycleListener(
    onResume: _refresh,
  );

  @override
  void initState() {
    super.initState();
    _lifecycleListener; // Initialise the lazy listener.
    _refresh();
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await Future.wait([
      widget.blockingController.load(),
      widget.permissionsController.refresh(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final blocking = widget.blockingController;
    final permissions = widget.permissionsController;

    return Scaffold(
      appBar: AppBar(title: const Text('App Blocker')),
      body: ListenableBuilder(
        listenable: Listenable.merge([blocking, permissions]),
        builder: (context, _) {
          final config = blocking.config;
          final canBlock = permissions.status.canBlock;
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _StatusCard(config: config, canBlock: canBlock),
                const SizedBox(height: 8),
                SwitchListTile(
                  title: const Text('Enable protection'),
                  value: config.protectionEnabled,
                  onChanged: blocking.isBusy
                      ? null
                      : blocking.setProtectionEnabled,
                ),
                ListTile(
                  leading: const Icon(Icons.apps),
                  title: const Text('Blocked applications'),
                  subtitle: Text('${config.blockedPackages.length} selected'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      Navigator.pushNamed(context, AppRoutes.installedApps),
                ),
                ListTile(
                  leading: Icon(
                    canBlock ? Icons.verified_user : Icons.warning_amber,
                    color: canBlock ? Colors.green : Colors.orange,
                  ),
                  title: const Text('Permissions'),
                  subtitle: Text(
                    canBlock
                        ? 'All required permissions granted'
                        : 'Action required',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      Navigator.pushNamed(context, AppRoutes.permissions),
                ),
                const Divider(),
                _BlockLog(config: config),
                for (final error in [blocking.error, permissions.error])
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
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.config, required this.canBlock});

  final BlockingConfig config;
  final bool canBlock;

  @override
  Widget build(BuildContext context) {
    final (String title, String detail, Color color) = switch (config) {
      BlockingConfig(protectionEnabled: false) => (
        'Protection is OFF',
        'Blocked apps can be opened normally.',
        Colors.grey,
      ),
      _ when !canBlock => (
        'Protection is ON but NOT ACTIVE',
        'The accessibility service is not running, so nothing is blocked. '
            'Open Permissions to fix this.',
        Colors.red,
      ),
      BlockingConfig(blockedPackages: final packages) when packages.isEmpty => (
        'Protection is ON',
        'No applications are selected yet.',
        Colors.orange,
      ),
      _ => (
        'Protection is ACTIVE',
        'Selected applications will be blocked when opened.',
        Colors.green,
      ),
    };

    return Card(
      color: color.withValues(alpha: 0.15),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(detail),
          ],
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
    return ListTile(
      leading: const Icon(Icons.history),
      title: Text('Blocks recorded: ${config.blockCount}'),
      subtitle: Text(
        lastAt == null
            ? 'Nothing blocked yet'
            : 'Last: ${config.lastBlockedPackage} at ${_formatTime(lastAt)}',
      ),
    );
  }

  static String _formatTime(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}:${two(time.second)}';
  }
}
