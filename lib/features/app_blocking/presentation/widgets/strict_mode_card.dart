import 'package:material_ui/material_ui.dart';

import '../../../../core/formatting/duration_format.dart';
import '../../../../core/platform/app_platform.dart';
import '../blocking_controller.dart';
import 'pin_dialog.dart';
import 'pin_recovery_section.dart';

/// Turns Strict mode on (creating a parent PIN) or unlocks it with that PIN.
/// Errors (wrong PIN, lockout, service off) appear in the home screen's error area.
class StrictModeCard extends StatelessWidget {
  const StrictModeCard({super.key, required this.controller});

  final BlockingController controller;

  // On iOS the system already stops a child deleting the app or revoking Screen
  // Time access, so Strict mode only has to lock this app's own controls.
  static String get _onText => isIOS
      ? 'This app\'s controls are locked. Enter the parent PIN to unlock.'
      : 'Settings, app stores, uninstalling and this app\'s controls are '
            'locked. Enter the parent PIN to unlock.';

  static String get _offText => isIOS
      ? 'Locks this app\'s controls (protection switch and blocked apps) '
            'behind a parent PIN, so they can\'t be changed on this device.'
      : 'Also blocks Settings, app stores and uninstalling (including from '
            'the home screen), so protection cannot be switched off, '
            'force-stopped or uninstalled from the phone. A parent PIN unlocks '
            'it.';

  Future<void> _turnOn(BuildContext context) async {
    final pin = await showPinDialog(context, mode: PinDialogMode.create);
    if (pin != null) await controller.enableStrictMode(pin);
  }

  Future<void> _unlock(BuildContext context) async {
    final pin = await showPinDialog(context, mode: PinDialogMode.enter);
    if (pin != null) await controller.disableStrictMode(pin);
  }

  @override
  Widget build(BuildContext context) {
    final isOn = controller.config.strictModeEnabled;
    // Android: the phone's screen lock is how a forgotten parent PIN is recovered,
    // so Strict mode can't be turned on without one.
    final needsScreenLock = !isIOS && !controller.config.deviceSecure;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(isOn ? Icons.lock : Icons.lock_open),
                const SizedBox(width: 8),
                Text(
                  isOn ? 'Strict mode is ON' : 'Strict mode is off',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(isOn ? _onText : _offText),
            const SizedBox(height: 8),
            if (isOn) ...[
              FilledButton.icon(
                onPressed: controller.isBusy ? null : () => _unlock(context),
                icon: const Icon(Icons.pin),
                label: const Text('Unlock with PIN'),
              ),
              if (!isIOS) PinRecoverySection(controller: controller),
            ] else if (needsScreenLock) ...[
              Text(
                'First set up a screen lock (PIN, pattern or password) on this '
                'phone. If the parent PIN is ever forgotten, the screen lock is '
                'how it is reset (after a '
                '${formatDuration(controller.config.pinRecoveryDelay)} wait).',
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: controller.openScreenLockSettings,
                icon: const Icon(Icons.screen_lock_portrait),
                label: const Text('Set up screen lock'),
              ),
            ] else
              OutlinedButton.icon(
                onPressed: controller.isBusy ? null : () => _turnOn(context),
                icon: const Icon(Icons.lock),
                label: const Text('Turn on Strict mode'),
              ),
          ],
        ),
      ),
    );
  }
}
