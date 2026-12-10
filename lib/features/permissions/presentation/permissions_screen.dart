import 'package:material_ui/material_ui.dart';

import '../../../core/platform/app_platform.dart';
import '../../../core/ui/app_tokens.dart';
import '../../../core/ui/cards.dart';
import '../../../core/ui/pills.dart';
import '../../../core/ui/tone.dart';
import 'permission_guide_sheet.dart';
import 'permissions_controller.dart';

/// "Phone permissions": what the app needs from the phone, each named by
/// what it does, with Android's own name underneath.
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
      appBar: AppBar(title: const Text('Phone permissions')),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.edge,
              AppSpace.xxs,
              AppSpace.edge,
              AppSpace.edge,
            ),
            children: [
              Text(
                isIOS
                    ? 'iPhone and iPad use one Screen Time permission, '
                          'approved by a parent.'
                    : 'Android asks you to allow these yourself. The app only '
                          'checks which app is open. It doesn’t read messages '
                          'or photos.',
                style: AppText.lead,
              ),
              const SizedBox(height: AppSpace.lg),
              if (isIOS) _iosCard(controller) else _androidCard(controller),
              if (controller.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.sm),
                  child: Text(
                    controller.error!,
                    style: AppText.small.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (!isIOS) ...[
                const SizedBox(height: AppSpace.lg),
                const NoteCard(
                  tone: Tone.paused,
                  text:
                      'Not needed: “Display over other apps”. The screen your '
                      'child sees comes from the accessibility service itself.',
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _androidCard(PermissionsController controller) {
    final status = controller.status;
    return RowGroup(
      children: [
        for (final permission in PhonePermission.values)
          NavRow(
            title: permission.title,
            subtitle: permission.subtitle,
            trailing: permission.isOn(status)
                ? const StatusChip('On', tone: Tone.protected)
                : const StatusChip('Turn on', tone: Tone.attention),
            onTap: () => showPermissionGuide(
              context,
              permission: permission,
              controller: controller,
            ),
          ),
        // Shown only when relevant, so it doesn't confuse everyone else.
        if (status.granted && !status.active)
          const Padding(
            padding: EdgeInsets.all(AppSpace.md),
            child: NoteCard(
              tone: Tone.attention,
              text:
                  'Accessibility is on in Settings, but not running. Switch it '
                  'off and on again.',
            ),
          ),
      ],
    );
  }

  /// iOS: one permission, Screen Time access, approved by a parent.
  Widget _iosCard(PermissionsController controller) {
    final approved = controller.status.granted;
    return AppCard(
      radius: AppRadius.row,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Screen Time access (required)',
                  style: AppText.label,
                ),
              ),
              StatusChip(
                approved ? 'Approved' : 'Not approved yet',
                tone: approved ? Tone.protected : Tone.attention,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            'Lets the app block the games you choose, using Apple’s Screen '
            'Time. This device must be signed in with your child’s Apple '
            'Account, in your Family Sharing group. A parent approves with '
            'their own Apple Account. After that, your child cannot turn it '
            'off or delete the app without you.',
            style: AppText.small.copyWith(fontSize: 14, height: 1.45),
          ),
          if (!approved) ...[
            const SizedBox(height: AppSpace.md),
            FilledButton(
              onPressed: controller.requestScreenTimeAccess,
              child: const Text('Request access'),
            ),
          ],
        ],
      ),
    );
  }
}
