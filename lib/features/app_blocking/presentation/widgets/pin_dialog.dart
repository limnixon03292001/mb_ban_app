import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

enum PinDialogMode { create, enter }

/// Asks for the parent PIN. Returns the PIN, or null if cancelled.
/// In [PinDialogMode.create] the PIN must be typed twice.
Future<String?> showPinDialog(
  BuildContext context, {
  required PinDialogMode mode,
}) => showDialog<String>(
  context: context,
  builder: (_) => _PinDialog(mode: mode),
);

class _PinDialog extends StatefulWidget {
  const _PinDialog({required this.mode});

  final PinDialogMode mode;

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  static final _pinFormat = RegExp(r'^\d{4,8}$');

  final _pin = TextEditingController();
  final _confirmation = TextEditingController();
  String? _error;

  bool get _isCreate => widget.mode == PinDialogMode.create;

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
      title: Text(_isCreate ? 'Create a parent PIN' : 'Enter parent PIN'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_isCreate)
            const Text(
              'This PIN will be needed to turn Strict mode off. '
              'Keep it away from the person being protected.',
            ),
          _PinField(controller: _pin, label: 'PIN', autofocus: true),
          if (_isCreate)
            _PinField(
              controller: _confirmation,
              label: 'Repeat PIN',
              onSubmitted: _submit,
            ),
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
          child: Text(_isCreate ? 'Turn on' : 'Unlock'),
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
