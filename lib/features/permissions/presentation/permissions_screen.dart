import 'package:material_ui/material_ui.dart';

import '../../../core/platform/app_platform.dart';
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
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ...(isIOS ? _iosCards(controller) : _androidCards(controller)),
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

  /// iOS: one permission, Screen Time access, approved by a parent.
  List<Widget> _iosCards(PermissionsController controller) => [
    _PermissionCard(
      title: 'Screen Time access (required)',
      granted: controller.status.granted,
      statusText: controller.status.granted ? 'Approved' : 'Not approved yet',
      explanation:
          'Lets App Blocker block the apps you choose, using Apple\'s Screen '
          'Time. This device must be signed in with your child\'s Apple '
          'Account, in your Family Sharing group. A parent approves with '
          'their own Apple Account. After that, your child cannot turn '
          'Screen Time access off or delete App Blocker without you.',
      buttonLabel: 'Request access',
      onPressed: controller.requestScreenTimeAccess,
    ),
  ];

  /// Android: the accessibility service, plus "restricted settings" for sideloads.
  List<Widget> _androidCards(PermissionsController controller) {
    final status = controller.status;
    return [
      _PermissionCard(
        title: '1. Accessibility service (required)',
        granted: status.granted,
        statusText: switch ((status.granted, status.active)) {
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
      _PermissionCard(
        title: '3. Usage access (for time limits)',
        granted: status.usageAccessGranted,
        statusText: status.usageAccessGranted ? 'Allowed' : 'Not allowed',
        explanation:
            'Lets App Blocker measure how long each app was used today, for '
            'daily time limits, and close an app that is still open when its '
            'allowed time ends. Find App Blocker in the list and allow it. '
            'Not needed if every selected app is simply always blocked. Set '
            'this up before turning on Strict mode, which locks Settings.',
        buttonLabel: 'Open Usage access settings',
        onPressed: controller.openUsageAccessSettings,
      ),
      const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Not required: "Display over other apps". The blocked screen '
            'uses an accessibility overlay, which needs no extra permission.',
          ),
        ),
      ),
    ];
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
