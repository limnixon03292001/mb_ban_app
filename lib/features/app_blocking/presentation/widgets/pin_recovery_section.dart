import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/formatting/duration_format.dart';
import '../blocking_controller.dart';

/// "Forgot PIN?" for Strict mode (Android): confirm the phone's screen lock, wait
/// (24 h), confirm it again. The countdown is visible to everyone and anyone can
/// cancel it, so a child who knows the screen lock can't use it as a quick bypass.
class PinRecoverySection extends StatefulWidget {
  const PinRecoverySection({super.key, required this.controller});

  final BlockingController controller;

  @override
  State<PinRecoverySection> createState() => _PinRecoverySectionState();
}

class _PinRecoverySectionState extends State<PinRecoverySection> {
  // Keeps the countdown text current while the card is on screen.
  late final Timer _ticker = Timer.periodic(
    const Duration(seconds: 15),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _ticker; // Start the lazy timer.
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  BlockingController get _controller => widget.controller;

  Future<void> _request() async {
    final delay = formatDuration(_controller.config.pinRecoveryDelay);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Forgot the parent PIN?'),
        content: Text(
          'You will confirm with this phone\'s screen lock (PIN, pattern or '
          'password). For safety, the PIN can only be reset $delay later. '
          'The countdown is shown here, and anyone can cancel it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _controller.requestPinRecovery();
  }

  @override
  Widget build(BuildContext context) {
    final availableAt = _controller.config.pinRecoveryAvailableAt;
    final busy = _controller.isBusy;

    if (availableAt == null) {
      return TextButton(
        onPressed: busy ? null : _request,
        child: const Text('Forgot PIN?'),
      );
    }

    final remaining = availableAt.difference(DateTime.now());
    final ready = remaining <= Duration.zero;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Text(
          ready
              ? 'PIN reset is available. Confirm the screen lock again to '
                    'turn Strict mode off.'
              : 'PIN reset requested. Available in ${formatDuration(remaining)}.',
        ),
        Wrap(
          spacing: 8,
          children: [
            if (ready)
              FilledButton.tonal(
                onPressed: busy ? null : _controller.completePinRecovery,
                child: const Text('Reset PIN now'),
              ),
            TextButton(
              onPressed: busy ? null : _controller.cancelPinRecovery,
              child: const Text('Cancel reset request'),
            ),
          ],
        ),
      ],
    );
  }
}
