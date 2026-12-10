import 'package:material_ui/material_ui.dart';

import '../../../core/ui/cards.dart';
import 'blocking_controller.dart';

/// "Pause blocking" / "Turn blocking back on": a button, never a switch, so it
/// can't be misread. Pausing asks first; both answer back with Undo.
Future<void> togglePause(
  BuildContext context,
  BlockingController blocking,
) async {
  final paused = !blocking.config.protectionEnabled;
  if (!paused) {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pause blocking?'),
        content: const Text(
          'Blocked games will open normally until you turn blocking back on.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Pause'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
  }
  final changed = await blocking.setProtectionEnabled(paused);
  if (!changed || !context.mounted) return;
  showChangeToast(
    context,
    paused ? 'Blocking is back on.' : 'Blocking is paused.',
    onUndo: () => blocking.setProtectionEnabled(!paused),
  );
}
