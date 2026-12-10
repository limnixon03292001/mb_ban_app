import 'package:material_ui/material_ui.dart';

import '../../../core/formatting/email_format.dart';
import '../../../core/ui/app_tokens.dart';
import '../../../core/ui/cards.dart';
import '../../../core/ui/tone.dart';
import '../../account/data/auth_service.dart';
import '../../account/presentation/account_screen.dart';
import '../../subscription/presentation/premium_scope.dart';
import 'blocking_controller.dart';
import 'widgets/pin_dialog.dart';

/// A forgotten parent PIN. Strict mode stays on the whole time.
///
/// The password of the account that set the PIN (forgotten? Firebase emails a
/// reset link to that account), then a new PIN.
class ForgotPinScreen extends StatefulWidget {
  const ForgotPinScreen({super.key, required this.blocking});

  final BlockingController blocking;

  @override
  State<ForgotPinScreen> createState() => _ForgotPinScreenState();
}

class _ForgotPinScreenState extends State<ForgotPinScreen> {
  final _password = TextEditingController();

  bool _verified = false;
  bool _working = false;
  String? _error;

  /// Shown right under the password box, where the parent is looking.
  String? _passwordError;
  String? _info;

  BlockingController get _blocking => widget.blocking;

  /// The account that set the PIN; null for PINs from older versions, which
  /// any signed-in account can reset.
  String? get _owner => _blocking.config.pinOwnerEmail;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) PremiumScope.read(context).clearError();
    });
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  bool _isOwner(String? email) =>
      email != null && (_owner == null || email.toLowerCase() == _owner);

  void _clearMessages() {
    _error = null;
    _passwordError = null;
    _info = null;
  }

  /// Signing in here means the password was just typed: that's the proof.
  Future<void> _signIn() async {
    setState(_clearMessages);
    final premium = PremiumScope.read(context);
    if (premium.isSignedIn) await premium.signOut();
    if (!mounted) return;
    await ensureParentAccount(context, mode: AccountMode.signIn);
    if (!mounted) return;
    setState(() {
      if (_isOwner(premium.user?.email)) {
        _verified = true;
      } else if (premium.user != null) {
        _error = 'That account didn’t set the PIN.';
      }
    });
  }

  Future<void> _confirmPassword() async {
    FocusScope.of(context).unfocus();
    if (_password.text.isEmpty) {
      setState(() => _passwordError = 'Type your password.');
      return;
    }
    setState(() {
      _clearMessages();
      _working = true;
    });
    final premium = PremiumScope.read(context);
    final ok = await premium.confirmPassword(_password.text);
    if (!mounted) return;
    setState(() {
      _working = false;
      if (ok) {
        _verified = true;
        _password.clear();
      } else if (premium.errorField == AuthField.password) {
        _passwordError = premium.error;
      } else {
        _error = premium.error;
      }
    });
  }

  Future<void> _forgotPassword(String email) async {
    FocusScope.of(context).unfocus();
    setState(_clearMessages);
    if (!await confirmPasswordReset(context, email) || !mounted) return;
    final premium = PremiumScope.read(context);
    final sent = await premium.sendPasswordReset(email);
    if (!mounted) return;
    setState(() {
      if (sent) {
        _info =
            'We sent a link to ${maskEmail(email)}. Open it on your own phone, '
            'choose a new password, then sign in here with it.';
      } else {
        _error = premium.error;
      }
    });
  }

  Future<void> _choosePin() async {
    final pin = await showPinDialog(context, mode: PinDialogMode.change);
    if (pin == null || !mounted) return;
    final saved = await _blocking.resetParentPin(pin);
    if (!mounted) return;
    if (!saved) {
      setState(() => _error = _blocking.error);
      // Said here only, not on Home as well.
      _blocking.clearError();
      return;
    }
    showChangeToast(context, 'New PIN saved. Strict mode is still on.');
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final premium = PremiumScope.of(context);
    final busy = _working || premium.isBusy || _blocking.isBusy;
    return Scaffold(
      appBar: AppBar(title: const Text('Forgot PIN')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.edge,
            AppSpace.xxs,
            AppSpace.edge,
            AppSpace.edge,
          ),
          children: [
            if (_verified)
              ..._newPinStep(busy)
            else ...[
              ..._passwordStep(premium.user?.email, busy),
            ],
            if (_info case final info?) ...[
              const SizedBox(height: AppSpace.md),
              NoteCard(icon: Icons.mark_email_read_outlined, text: info),
            ],
            if (_error case final error?) ...[
              const SizedBox(height: AppSpace.md),
              NoteCard(tone: Tone.attention, text: error),
            ],
            if (busy) ...[
              const SizedBox(height: AppSpace.md),
              const Center(child: CircularProgressIndicator()),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _passwordStep(String? email, bool busy) {
    final owner = _owner;
    final isOwner = _isOwner(email);
    return [
      Text('Use your account password', style: AppText.title),
      const SizedBox(height: AppSpace.sm),
      Text(
        owner == null
            ? 'Type the password of your parent account.'
            : 'Type the password of the account that set the PIN: '
                  '${maskEmail(owner)}.',
        style: AppText.lead,
      ),
      const SizedBox(height: AppSpace.lg),
      if (isOwner) ...[
        TextField(
          controller: _password,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          onSubmitted: (_) => _confirmPassword(),
          onChanged: (_) {
            if (_passwordError != null) setState(() => _passwordError = null);
          },
          decoration: InputDecoration(
            labelText: 'Password',
            errorText: _passwordError,
          ),
        ),
        const SizedBox(height: AppSpace.md),
        FilledButton(
          onPressed: busy ? null : _confirmPassword,
          child: const Text('Continue'),
        ),
        TextButton(
          onPressed: busy ? null : () => _forgotPassword(owner ?? email!),
          child: const Text('Forgot password?'),
        ),
      ] else ...[
        if (email != null) ...[
          NoteCard(
            tone: Tone.attention,
            icon: Icons.person_off_outlined,
            text:
                'This phone is signed in as ${maskEmail(email)}, which didn’t '
                'set the PIN.',
          ),
          const SizedBox(height: AppSpace.md),
        ],
        FilledButton(
          onPressed: busy ? null : _signIn,
          child: Text(email == null ? 'Sign in' : 'Use a different account'),
        ),
        // The PIN belongs to the email address, so a new account with the
        // same email (confirmed in that inbox) works as well.
        if (owner != null) ...[
          const SizedBox(height: AppSpace.md),
          Text(
            'Deleted that account? Tap “${email == null ? 'Sign in' : 'Use a '
                      'different account'}”, then “Create a new account” with '
            '${maskEmail(owner)}. It can reset the PIN too.',
            style: AppText.small.copyWith(fontSize: 14),
          ),
        ],
      ],
    ];
  }

  List<Widget> _newPinStep(bool busy) => [
    Text('Choose a new PIN', style: AppText.title),
    const SizedBox(height: AppSpace.sm),
    const NoteCard(
      icon: Icons.check_circle_outline,
      text: 'Confirmed. Choose a new parent PIN. Strict mode stays on.',
    ),
    const SizedBox(height: AppSpace.lg),
    FilledButton(
      onPressed: busy ? null : _choosePin,
      child: const Text('Choose a new PIN'),
    ),
  ];
}
