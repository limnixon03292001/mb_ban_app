import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../blocking_controller.dart';

/// [create]: the first PIN (turns Strict mode on). [enter]: unlock, or confirm
/// another protected action. [change]: a new PIN after a forgotten one.
enum PinDialogMode { create, enter, change }

/// Asks for the parent PIN. Returns the PIN, or null if cancelled.
/// A new PIN ([PinDialogMode.create], [PinDialogMode.change]) must be typed
/// twice. [actionLabel] replaces the button text, e.g. "Sign out".
Future<String?> showPinDialog(
  BuildContext context, {
  required PinDialogMode mode,
  String? actionLabel,
}) => showDialog<String>(
  context: context,
  builder: (_) => _PinDialog(mode: mode, actionLabel: actionLabel),
);

/// Before a protected action while Strict mode is on (signing out, deleting
/// the account): asks for the parent PIN and checks it natively. True straight
/// away when Strict mode is off. False when cancelled (nothing shown) or wrong
/// (a snackbar says why, once).
Future<bool> requireParentPin(
  BuildContext context,
  BlockingController blocking, {
  required String action,
}) async {
  if (!blocking.config.strictModeEnabled) return true;
  final pin = await showPinDialog(
    context,
    mode: PinDialogMode.enter,
    actionLabel: action,
  );
  if (pin == null) return false;
  final problem = await blocking.verifyParentPin(pin);
  if (problem != null && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(problem), persist: false));
  }
  return problem == null;
}

class _PinDialog extends StatefulWidget {
  const _PinDialog({required this.mode, this.actionLabel});

  final PinDialogMode mode;
  final String? actionLabel;

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  static final _pinFormat = RegExp(r'^\d{4,8}$');

  final _pin = TextEditingController();
  final _confirmation = TextEditingController();
  String? _error;

  /// A new PIN, typed twice.
  bool get _isCreate => widget.mode != PinDialogMode.enter;

  @override
  void dispose() {
    _pin.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  void _submit() {
    final pin = _pin.text;
    final String? error;
    if (!_pinFormat.hasMatch(pin)) {
      error = 'The PIN must be 4 to 8 digits.';
    } else if (_isCreate && pin != _confirmation.text) {
      error = 'The PINs do not match.';
    } else {
      error = null;
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, pin);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      // Scrolls instead of squeezing the fields away when the keyboard is up on
      // a small screen.
      scrollable: true,
      title: Text(switch (widget.mode) {
        PinDialogMode.create => 'Create a parent PIN',
        PinDialogMode.enter => 'Enter parent PIN',
        PinDialogMode.change => 'Choose a new PIN',
      }),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_isCreate) ...[
            Text(
              widget.mode == PinDialogMode.change
                  ? 'The old PIN stops working. Strict mode stays on. '
                        'Keep the new PIN away from the person being protected.'
                  : 'This PIN will be needed to turn Strict mode off. '
                        'Keep it away from the person being protected.',
            ),
            const SizedBox(height: 12),
          ],
          _PinField(controller: _pin, label: 'PIN', autofocus: true),
          if (_isCreate) ...[
            const SizedBox(height: 8),
            _PinField(
              controller: _confirmation,
              label: 'Repeat PIN',
              onSubmitted: _submit,
            ),
          ],
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(switch (widget.mode) {
            PinDialogMode.create => 'Turn on',
            PinDialogMode.enter => widget.actionLabel ?? 'Unlock',
            PinDialogMode.change => 'Save PIN',
          }),
        ),
      ],
    );
  }
}

class _PinField extends StatelessWidget {
  const _PinField({
    required this.controller,
    required this.label,
    this.autofocus = false,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final bool autofocus;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      obscureText: true,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      maxLength: 8,
      decoration: InputDecoration(labelText: label),
      onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
    );
  }
}
