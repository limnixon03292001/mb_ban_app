import 'package:material_ui/material_ui.dart';

import '../../../core/formatting/email_format.dart';
import '../../../core/ui/app_tokens.dart';
import '../../../core/ui/cards.dart';
import '../../../core/ui/tone.dart';
import '../../subscription/presentation/premium_scope.dart';
import '../data/auth_service.dart';

enum AccountMode { create, signIn }

/// Before anything that needs the parent's account (the trial, buying, Strict
/// mode): true straight away when signed in with a confirmed email, otherwise
/// opens [AccountScreen] and returns whether that worked.
Future<bool> ensureParentAccount(
  BuildContext context, {
  AccountMode mode = AccountMode.create,
}) async {
  final premium = PremiumScope.read(context);
  if (premium.isSignedIn) return true;
  if (!premium.canSignIn) return false;
  final done = await Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => AccountScreen(initialMode: mode)),
  );
  return done == true && premium.isSignedIn;
}

/// The parent account: create one or sign in (email and password), then
/// confirm the email with the link Firebase sends. Pops true once signed in
/// with a confirmed email.
///
/// Errors appear where the parent is looking: under the field they're about
/// ("Wrong email or password." under Password), otherwise just above the
/// button. The keyboard closes on submit so they're in view.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, this.initialMode = AccountMode.create});

  final AccountMode initialMode;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  static const minPasswordLength = 8;

  late AccountMode _mode = widget.initialMode;
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  bool _showPassword = false;

  // Checks done here, before asking Firebase. Firebase's own errors come from
  // the controller ([PremiumController.error] and its field).
  String? _emailError;
  String? _passwordError;
  String? _repeatError;
  String? _formError;

  /// "Sent again." and the like.
  String? _info;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) PremiumScope.read(context).clearError();
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _repeat.dispose();
    super.dispose();
  }

  bool get _creating => _mode == AccountMode.create;

  /// Typing again or switching: the old messages no longer apply.
  void _clearMessages() {
    _emailError = null;
    _passwordError = null;
    _repeatError = null;
    _formError = null;
    _info = null;
    final premium = PremiumScope.read(context);
    if (premium.error != null) premium.clearError();
  }

  void _onEdited(String _) {
    if (_emailError == null &&
        _passwordError == null &&
        _repeatError == null &&
        _formError == null &&
        PremiumScope.read(context).error == null) {
      return;
    }
    setState(_clearMessages);
  }

  void _switchMode() => setState(() {
    _mode = _creating ? AccountMode.signIn : AccountMode.create;
    _repeat.clear();
    _clearMessages();
  });

  static bool _looksLikeEmail(String text) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text);

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    final password = _password.text;
    setState(() {
      _clearMessages();
      if (!_looksLikeEmail(email)) {
        _emailError = email.isEmpty
            ? 'Type your email address.'
            : 'That doesn’t look like an email address.';
      } else if (password.isEmpty) {
        _passwordError = 'Type your password.';
      } else if (_creating && password.length < minPasswordLength) {
        _passwordError = 'At least $minPasswordLength characters, please.';
      } else if (_creating && password != _repeat.text) {
        _repeatError = 'The passwords don’t match.';
      }
    });
    if (_emailError != null || _passwordError != null || _repeatError != null) {
      return;
    }

    final premium = PremiumScope.read(context);
    final ok = _creating
        ? await premium.createAccount(email, password)
        : await premium.signIn(email, password);
    if (!mounted || !ok) return;
    _password.clear();
    _repeat.clear();
    // Signed in with a confirmed email: done. Otherwise the confirm step shows.
    if (premium.isSignedIn) Navigator.of(context).pop(true);
  }

  Future<void> _forgotPassword() async {
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    setState(_clearMessages);
    if (!_looksLikeEmail(email)) {
      setState(() => _emailError = 'Type your email address first.');
      return;
    }
    if (!await confirmPasswordReset(context, email) || !mounted) return;
    if (await PremiumScope.read(context).sendPasswordReset(email) && mounted) {
      setState(
        () => _info =
            'If there’s an account for $email, we’ve sent it a link to '
            'choose a new password. Open it on your own phone.',
      );
    }
  }

  Future<void> _checkConfirmed() async {
    setState(_clearMessages);
    final premium = PremiumScope.read(context);
    if (await premium.checkEmailConfirmed()) {
      if (mounted) Navigator.of(context).pop(true);
    } else if (mounted && premium.error == null) {
      setState(
        () => _formError =
            'Not confirmed yet. Open the link in the email first, then try '
            'again.',
      );
    }
  }

  Future<void> _resend() async {
    setState(_clearMessages);
    if (await PremiumScope.read(context).resendEmailConfirmation() && mounted) {
      setState(() => _info = 'Sent again. It can take a minute to arrive.');
    }
  }

  Future<void> _useOtherEmail() async {
    setState(_clearMessages);
    await PremiumScope.read(context).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final premium = PremiumScope.of(context);
    final unconfirmed = premium.unconfirmedAccount;
    final field = premium.errorField;
    final serverError = premium.error;

    final messages = _Messages(
      info: _info,
      // Not about one field: shown above the button.
      error: _formError ?? (field == null ? serverError : null),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Parent account')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.edge,
            AppSpace.xxs,
            AppSpace.edge,
            AppSpace.edge,
          ),
          children: unconfirmed != null
              ? _confirmStep(
                  unconfirmed.email ?? 'your email',
                  premium.isBusy,
                  messages,
                )
              : _form(
                  premium.isBusy,
                  messages,
                  emailError:
                      _emailError ??
                      (field == AuthField.email ? serverError : null),
                  passwordError:
                      _passwordError ??
                      (field == AuthField.password ? serverError : null),
                ),
        ),
      ),
    );
  }

  List<Widget> _form(
    bool busy,
    _Messages messages, {
    String? emailError,
    String? passwordError,
  }) => [
    Text(
      _creating ? 'Create a parent account' : 'Sign in',
      style: AppText.title,
    ),
    const SizedBox(height: AppSpace.sm),
    Text(
      _creating
          ? 'Premium and the parent PIN belong to this account, so they work '
                'on every phone you sign in on.'
          : 'Use the email and password of your parent account.',
      style: AppText.lead,
    ),
    const SizedBox(height: AppSpace.lg),
    TextField(
      controller: _email,
      keyboardType: TextInputType.emailAddress,
      autocorrect: false,
      enableSuggestions: false,
      autofillHints: const [AutofillHints.email],
      textInputAction: TextInputAction.next,
      onChanged: _onEdited,
      decoration: InputDecoration(labelText: 'Email', errorText: emailError),
    ),
    const SizedBox(height: AppSpace.sm),
    TextField(
      controller: _password,
      obscureText: !_showPassword,
      autocorrect: false,
      enableSuggestions: false,
      autofillHints: [
        _creating ? AutofillHints.newPassword : AutofillHints.password,
      ],
      textInputAction: _creating ? TextInputAction.next : TextInputAction.done,
      onChanged: _onEdited,
      onSubmitted: _creating ? null : (_) => _submit(),
      decoration: InputDecoration(
        labelText: 'Password',
        errorText: passwordError,
        errorMaxLines: 2,
        helperText: _creating
            ? 'At least $minPasswordLength characters, just for this app'
            : null,
        suffixIcon: IconButton(
          tooltip: _showPassword ? 'Hide password' : 'Show password',
          icon: Icon(
            _showPassword
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
          ),
          onPressed: () => setState(() => _showPassword = !_showPassword),
        ),
      ),
    ),
    if (!_creating)
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: busy ? null : _forgotPassword,
          child: const Text('Forgot password?'),
        ),
      ),
    if (_creating) ...[
      const SizedBox(height: AppSpace.sm),
      TextField(
        controller: _repeat,
        obscureText: !_showPassword,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.done,
        onChanged: _onEdited,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText: 'Repeat password',
          errorText: _repeatError,
        ),
      ),
      const SizedBox(height: AppSpace.md),
      const NoteCard(
        tone: Tone.attention,
        icon: Icons.mail_lock_outlined,
        text:
            'Use an email that isn’t signed in on this phone. Password reset '
            'links are sent there, and the password also unlocks a forgotten '
            'parent PIN.',
      ),
    ],
    ...messages.build(),
    const SizedBox(height: AppSpace.lg),
    // The spinner sits inside the button: nothing on the screen moves while
    // waiting, so a second tap can't land on another button.
    FilledButton(
      onPressed: busy ? null : _submit,
      child: busy
          ? const _ButtonSpinner()
          : Text(_creating ? 'Create account' : 'Sign in'),
    ),
    TextButton(
      onPressed: busy ? null : _switchMode,
      child: Text(
        _creating ? 'I already have an account' : 'Create a new account',
      ),
    ),
  ];

  List<Widget> _confirmStep(String email, bool busy, _Messages messages) => [
    Text('Confirm your email', style: AppText.title),
    const SizedBox(height: AppSpace.sm),
    Text(
      'We sent a link to ${maskEmail(email)}. Open it on your own phone, then '
      'come back here. Not there? Check the spam folder.',
      style: AppText.lead,
    ),
    ...messages.build(),
    const SizedBox(height: AppSpace.lg),
    FilledButton(
      onPressed: busy ? null : _checkConfirmed,
      child: busy ? const _ButtonSpinner() : const Text('I’ve confirmed it'),
    ),
    TextButton(
      onPressed: busy ? null : _resend,
      child: const Text('Send the link again'),
    ),
    TextButton(
      onPressed: busy ? null : _useOtherEmail,
      child: const Text('Use a different email'),
    ),
  ];
}

/// What happened, just above the main button: a note, or an error not about
/// one field.
class _Messages {
  const _Messages({this.info, this.error});

  final String? info;
  final String? error;

  List<Widget> build() => [
    if (info case final info?) ...[
      const SizedBox(height: AppSpace.md),
      NoteCard(icon: Icons.mark_email_read_outlined, text: info),
    ],
    if (error case final error?) ...[
      const SizedBox(height: AppSpace.md),
      NoteCard(tone: Tone.attention, text: error),
    ],
  ];
}

/// "Working on it", inside a disabled button.
class _ButtonSpinner extends StatelessWidget {
  const _ButtonSpinner();

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 22,
    child: CircularProgressIndicator(strokeWidth: 2.5),
  );
}

/// Before emailing a password reset link: a reset email nobody asked for is
/// confusing, so "Forgot password?" always asks first.
Future<bool> confirmPasswordReset(BuildContext context, String email) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset your password?'),
        content: Text(
          'We’ll email a link to choose a new password to $email. Open it on '
          'your own phone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send link'),
          ),
        ],
      ),
    ) ??
    false;
