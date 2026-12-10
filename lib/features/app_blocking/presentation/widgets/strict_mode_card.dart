import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/app_platform.dart';
import '../../../../core/ui/app_tokens.dart';
import '../../../../core/ui/cards.dart';
import '../../../../core/ui/pills.dart';
import '../../../../core/ui/tone.dart';
import '../../../account/presentation/account_screen.dart';
import '../../../subscription/presentation/premium_scope.dart';
import '../blocking_controller.dart';
import '../forgot_pin_screen.dart';
import 'pin_dialog.dart';

/// Strict mode with a parent PIN: turns it on (creating the PIN) or unlocks
/// it. Errors (wrong PIN, lockout, service off) appear under the card.
///
/// Android: the parent signs in to their account first: its password resets a
/// forgotten PIN.
class StrictModeCard extends StatefulWidget {
  const StrictModeCard({super.key, required this.controller});

  final BlockingController controller;

  @override
  State<StrictModeCard> createState() => _StrictModeCardState();
}

class _StrictModeCardState extends State<StrictModeCard> {
  /// The parent ticked "this email isn't signed in on this phone": otherwise
  /// the child could reset the account password.
  bool _emailNotOnPhone = false;

  BlockingController get controller => widget.controller;

  // On iOS the system already stops a child deleting the app or revoking Screen
  // Time access, so Strict mode only has to lock this app's own controls.
  static String get _onText => isIOS
      ? 'This app’s controls are locked. Enter the parent PIN to unlock.'
      : 'Settings, app stores, uninstalling and this app’s controls are '
            'locked. Enter the parent PIN to unlock.';

  static String get _offText => isIOS
      ? 'Locks this app’s controls (blocking and the games list) behind a '
            'parent PIN, so they can’t be changed on this device.'
      : 'Also blocks Settings, app stores and uninstalling (including from '
            'the home screen), so blocking can’t be switched off or the app '
            'removed from this phone. A parent PIN unlocks it.';

  Future<void> _turnOn(BuildContext context, String? ownerEmail) async {
    final pin = await showPinDialog(context, mode: PinDialogMode.create);
    if (pin == null) return;
    final on = await controller.enableStrictMode(pin, ownerEmail: ownerEmail);
    if (on && context.mounted) {
      showChangeToast(
        context,
        'Strict mode is on. Only the parent PIN unlocks it.',
      );
    }
  }

  Future<void> _unlock(BuildContext context) async {
    final pin = await showPinDialog(context, mode: PinDialogMode.enter);
    if (pin == null) return;
    final off = await controller.disableStrictMode(pin);
    if (off && context.mounted) {
      showChangeToast(
        context,
        isIOS
            ? 'Strict mode is off. This app’s controls are unlocked.'
            : 'Strict mode is off. Settings and app stores are open again.',
      );
    }
  }

  void _forgotPin(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<bool>(
      builder: (_) => ForgotPinScreen(blocking: controller),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final isOn = controller.config.strictModeEnabled;
    final premium = PremiumScope.of(context);
    final email = premium.user?.email;
    final needsSignIn = !isIOS && email == null;
    // On: a deep green card with light text, so it's obvious at a glance.
    final textColor = isOn ? AppColors.surface : AppColors.ink;
    final bodyStyle = AppText.body.copyWith(
      fontSize: 15,
      height: 1.45,
      color: isOn ? AppColors.mint : AppColors.body,
    );
    return AppCard(
      color: isOn ? AppColors.mintInk : AppColors.surface,
      borderColor: isOn ? AppColors.mintInk : AppColors.cardBorder,
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (isOn) ...[
                const Icon(Icons.lock, color: AppColors.mint, size: 22),
                const SizedBox(width: AppSpace.xs),
              ],
              Expanded(
                child: Text(
                  isOn ? 'Strict mode is ON' : 'Strict mode is off',
                  style: AppText.section.copyWith(color: textColor),
                ),
              ),
              StatusChip(
                isOn ? 'On' : 'Off',
                tone: isOn ? Tone.protected : Tone.paused,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          Text(isOn ? _onText : _offText, style: bodyStyle),
          const SizedBox(height: AppSpace.md),
          if (isOn) ...[
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.surface,
                foregroundColor: AppColors.mintInk,
              ),
              onPressed: controller.isBusy ? null : () => _unlock(context),
              child: const Text('Unlock with PIN'),
            ),
            if (!isIOS)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: AppColors.mint),
                onPressed: () => _forgotPin(context),
                child: const Text('Forgot PIN?'),
              ),
          ] else if (needsSignIn) ...[
            NoteCard(
              tone: Tone.attention,
              icon: Icons.mail_outline,
              text: premium.canSignIn
                  ? 'First, sign in to your parent account. If you ever '
                        'forget the PIN, its password lets you choose a new '
                        'one.'
                  : 'Accounts aren’t set up in this version, so Strict mode '
                        'can’t be turned on.',
            ),
            const SizedBox(height: AppSpace.sm),
            FilledButton(
              onPressed: premium.isBusy || !premium.canSignIn
                  ? null
                  : () => ensureParentAccount(context),
              child: const Text('Sign in or create account'),
            ),
          ] else ...[
            if (email != null) ...[
              _EmailCheck(
                email: email,
                checked: _emailNotOnPhone,
                onChanged: (value) => setState(() => _emailNotOnPhone = value),
              ),
              const SizedBox(height: AppSpace.md),
            ],
            FilledButton(
              onPressed:
                  controller.isBusy || (email != null && !_emailNotOnPhone)
                  ? null
                  : () => _turnOn(context, email),
              child: const Text('Turn on Strict mode'),
            ),
          ],
        ],
      ),
    );
  }
}

/// "One check first": why the parent's email mustn't be open on the child's
/// phone, and a box to tick before Strict mode can be turned on.
class _EmailCheck extends StatelessWidget {
  const _EmailCheck({
    required this.email,
    required this.checked,
    required this.onChanged,
  });

  final String email;
  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    // A Material (not a coloured box), so the checkbox row's ripple shows.
    return Material(
      color: AppColors.panel,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('One check first', style: AppText.labelSmall),
            const SizedBox(height: AppSpace.xxs),
            Text(
              'If you forget the PIN, you unlock it with your account password. '
              'If you forget that too, we email a reset link to $email. So that '
              'email must not be open on this phone (for example in Gmail), or '
              'your child could use it.',
              style: AppText.small.copyWith(
                fontSize: 14,
                color: AppColors.body,
              ),
            ),
            CheckboxListTile(
              value: checked,
              onChanged: (value) => onChanged(value ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: Text(
                'I checked: $email isn’t signed in on this phone.',
                style: AppText.label.copyWith(fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
