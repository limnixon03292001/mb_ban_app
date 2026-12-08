import 'package:material_ui/material_ui.dart';

import 'permissions_controller.dart';

class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key, required this.controller});

  final PermissionsController controller;

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen> {
  // The user grants these in system Settings; re-check when they return.
  late final AppLifecycleListener _lifecycleListener = AppLifecycleListener(
    onResume: widget.controller.refresh,
  );

  @override
  void initState() {
    super.initState();
    _lifecycleListener; // Initialise the lazy listener.
    widget.controller.refresh();
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return Scaffold(
      appBar: AppBar(title: const Text('Permissions')),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final status = controller.status;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _PermissionCard(
                title: '1. Accessibility service (required)',
                granted: status.accessibilityServiceEnabled,
                statusText: switch ((
                  status.accessibilityServiceEnabled,
                  status.accessibilityServiceRunning,
                )) {
                  (true, true) => 'Enabled and running',
                  (true, false) =>
                    'Enabled in Settings, but the service is not running. '
                        'Turn it off and on again.',
                  _ => 'Disabled',
                },
                explanation:
                    'Lets the app see which app is opened, so it can cover a '
                    'blocked app with the "blocked" screen. In Settings, open '
                    'Accessibility > "App Blocker protection" (sometimes under '
                    '"Downloaded apps" or "Installed apps") and switch it on.',
                buttonLabel: 'Open Accessibility settings',
                onPressed: controller.openAccessibilitySettings,
              ),
              _PermissionCard(
                title: '2. Allow restricted settings (Android 13+, if needed)',
                explanation:
                    'If the switch above is greyed out with a "Restricted '
                    'setting" message, Android is protecting you because the '
                    'app was not installed from an app store. Open App info, '
                    'tap the ⋮ menu > "Allow restricted settings", then return '
                    'to step 1.',
                buttonLabel: 'Open App info',
                onPressed: controller.openAppDetailsSettings,
              ),
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Not required by this approach:\n'
                    '• Usage access: the accessibility service already reports '
                    'the foreground app, without polling.\n'
                    '• Display over other apps: the blocked screen uses an '
                    'accessibility overlay, which needs no extra permission.',
                  ),
                ),
              ),
              if (controller.error != null)
                Text(
                  controller.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.title,
    required this.explanation,
    required this.buttonLabel,
    required this.onPressed,
    this.granted,
    this.statusText,
  });

  final String title;
  final String explanation;
  final String buttonLabel;
  final VoidCallback onPressed;

  /// Null when the state cannot be detected through a public API.
  final bool? granted;
  final String? statusText;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            if (granted != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    granted! ? Icons.check_circle : Icons.cancel,
                    color: granted! ? Colors.green : Colors.red,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(statusText ?? '')),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Text(explanation),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: onPressed, child: Text(buttonLabel)),
          ],
        ),
      ),
    );
  }
}
