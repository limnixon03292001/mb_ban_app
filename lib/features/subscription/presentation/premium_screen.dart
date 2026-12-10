import 'package:material_ui/material_ui.dart';

import '../../../core/ui/app_tokens.dart';
import '../../../core/ui/cards.dart';
import '../../../core/ui/tone.dart';
import '../../account/presentation/account_screen.dart';
import '../../app_blocking/presentation/blocking_controller.dart';
import '../../app_blocking/presentation/widgets/pin_dialog.dart';
import '../domain/premium_status.dart';
import 'paywall_screen.dart';
import 'plan_status_banner.dart';
import 'premium_controller.dart';
import 'premium_scope.dart';

/// Settings › Premium: the plan and when it renews or ends, managing it in
/// Google Play, restoring it, and the parent's account.
class PremiumScreen extends StatelessWidget {
  const PremiumScreen({super.key, required this.blocking});

  /// For the parent PIN: in Strict mode, signing out or deleting the account
  /// needs it, so a child can't switch Premium off on this phone.
  final BlockingController blocking;

  @override
  Widget build(BuildContext context) {
    final premium = PremiumScope.of(context);
    final status = premium.status;
    return Scaffold(
      appBar: AppBar(title: const Text('Premium')),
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
            const PlanStatusBanner(),
            if (premium.isDeveloperUnlock) ...[
              const SizedBox(height: AppSpace.sm),
              const NoteCard(
                tone: Tone.attention,
                icon: Icons.developer_mode_outlined,
                text:
                    'Developer build: everything is unlocked because no '
                    'RevenueCat key was set. Release builds never do this.',
              ),
            ],
            if (status.hasBillingIssue) ...[
              const SizedBox(height: AppSpace.sm),
              const NoteCard(
                tone: Tone.attention,
                icon: Icons.credit_card_off_outlined,
                text:
                    'Your last payment didn’t go through. Update your payment '
                    'method in Google Play to keep Premium.',
              ),
            ],
            if (premium.error case final error?) ...[
              const SizedBox(height: AppSpace.sm),
              NoteCard(text: error, tone: Tone.attention),
            ],
            const SizedBox(height: AppSpace.lg),
            const GroupLabel('Subscription'),
            RowGroup(
              children: [
                // Only a paid plan is in Google Play; the free trial isn't.
                if (premium.hasPaidPremium)
                  NavRow(
                    title: 'Manage subscription',
                    subtitle: 'Change plan, payment, or cancel in Google Play',
                    onTap: premium.isBusy
                        ? null
                        : premium.openManageSubscription,
                  ),
                NavRow(
                  title: 'Restore purchases',
                  subtitle: 'Bought Premium before? Find it again',
                  onTap: premium.isBusy || !premium.canBuy
                      ? null
                      : () => _restore(context, premium),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            const GroupLabel('Account'),
            _accountRows(context, premium),
          ],
        ),
      ),
    );
  }

  Widget _accountRows(BuildContext context, PremiumController premium) {
    final user = premium.user;
    if (premium.unconfirmedAccount case final pending?) {
      return RowGroup(
        children: [
          NavRow(
            title: pending.email ?? 'Your account',
            subtitle: 'Email not confirmed yet. Tap to finish.',
            leading: const Icon(Icons.mark_email_unread_outlined),
            onTap: premium.isBusy ? null : () => _signIn(context, premium),
          ),
        ],
      );
    }
    if (user == null) {
      return RowGroup(
        children: [
          NavRow(
            title: 'Sign in or create account',
            subtitle: premium.canSignIn
                ? 'Already have Premium? Sign in to use it on this phone'
                : 'Accounts aren’t set up in this version yet',
            onTap: premium.isBusy || !premium.canSignIn
                ? null
                : () => _signIn(context, premium),
          ),
        ],
      );
    }
    return RowGroup(
      children: [
        NavRow(
          title: user.email ?? user.name ?? 'Signed in',
          subtitle: 'Premium works on every phone you sign in on',
          leading: const Icon(Icons.account_circle_outlined),
        ),
        NavRow(
          title: 'Sign out',
          subtitle: 'This phone goes back to the free version',
          onTap: premium.isBusy ? null : () => _signOut(context, premium),
        ),
        NavRow(
          title: 'Delete account',
          onTap: premium.isBusy ? null : () => _delete(context, premium),
        ),
      ],
    );
  }

  static Future<void> _restore(
    BuildContext context,
    PremiumController premium,
  ) async {
    final found = await premium.restore();
    if (!context.mounted || premium.error != null) return;
    showChangeToast(context, restoreResultText(premium, found: found));
  }

  static Future<void> _signIn(
    BuildContext context,
    PremiumController premium,
  ) async {
    final signedIn = await ensureParentAccount(
      context,
      mode: AccountMode.signIn,
    );
    if (!signedIn || !context.mounted) return;
    showChangeToast(context, signedInText(premium));
  }

  Future<void> _signOut(BuildContext context, PremiumController premium) async {
    final pinOk = await requireParentPin(context, blocking, action: 'Sign out');
    if (!pinOk || !context.mounted) return;
    final confirmed = await _confirm(
      context,
      title: 'Sign out?',
      text: premium.isPremium
          ? 'Premium stays with your account. On this phone, blocked apps stay '
                'blocked, but times and limits pause until you sign in again.'
          : 'You can sign in again at any time.',
      action: 'Sign out',
    );
    if (!confirmed) return;
    await premium.signOut();
  }

  Future<void> _delete(BuildContext context, PremiumController premium) async {
    // A forgotten PIN is reset with the account that set it: deleting it while
    // Strict mode is on would take that way back in away.
    if (blocking.config.strictModeEnabled) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Turn off Strict mode first'),
          content: const Text(
            'If the parent PIN is ever forgotten, it’s reset with your '
            'account. So the account can’t be deleted while Strict mode is '
            'on. Turn it off in Settings › Parent PIN, then delete the account.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }
    final status = premium.status;
    // A paid Premium (not the debug unlock) needs a clearer stop: deleting the
    // account doesn't cancel it in Google Play, and it can't move to a new one.
    final confirmed = premium.hasPaidPremium && !premium.isDeveloperUnlock
        ? await _confirmWithPremium(context, premium, status)
        : await _confirm(
            context,
            title: 'Delete your account?',
            text:
                'This deletes your account for good. You can create a new '
                'one at any time.',
            action: 'Delete account',
          );
    if (!confirmed || !context.mounted) return;
    final password = await _askPassword(context);
    if (password == null || !context.mounted) return;
    if (await premium.deleteAccount(password) && context.mounted) {
      showChangeToast(context, 'Your account was deleted.');
    }
  }

  /// "You still have Premium": when it renews or ends, why deleting isn't
  /// cancelling, and Manage subscription right there. Deleting stays possible
  /// (Google Play requires it).
  static Future<bool> _confirmWithPremium(
    BuildContext context,
    PremiumController premium,
    PremiumStatus status,
  ) async {
    final when = describePremium(status);
    final renews = status.willRenew;
    final choice = await showDialog<_DeleteChoice>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('You still have Premium'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NoteCard(
                tone: renews ? Tone.attention : Tone.paused,
                icon: Icons.event_repeat_outlined,
                text: when,
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                renews
                    ? 'Deleting your account doesn’t cancel your subscription. '
                          'Google Play keeps charging you, and the '
                          'subscription can’t move to a new account. Cancel it '
                          'in Google Play first.'
                    : 'Your subscription is already cancelled. If you delete '
                          'your account now, the Premium time you have left '
                          'is lost.',
                style: AppText.body.copyWith(color: AppColors.body),
              ),
            ],
          ),
        ),
        actions: [
          if (renews)
            FilledButton(
              onPressed: () => Navigator.pop(context, _DeleteChoice.manage),
              child: const Text('Manage subscription'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context, _DeleteChoice.cancel),
            child: const Text('Keep my account'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, _DeleteChoice.delete),
            child: const Text('Delete anyway'),
          ),
        ],
      ),
    );
    if (choice == _DeleteChoice.manage) await premium.openManageSubscription();
    return choice == _DeleteChoice.delete;
  }

  /// Firebase deletes an account only right after its password was typed.
  static Future<String?> _askPassword(BuildContext context) =>
      showDialog<String>(
        context: context,
        builder: (_) => const _PasswordDialog(),
      );

  static Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String text,
    required String action,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
}

/// "Free", "Trial", "Premium": the short status for chips.
String premiumLabel(PremiumStatus status) => !status.isActive
    ? 'Free'
    : status.isTrial
    ? 'Free trial'
    : 'Premium';

enum _DeleteChoice { manage, cancel, delete }

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (_password.text.isEmpty) return;
    Navigator.pop(context, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Type your password'),
      content: TextField(
        controller: _password,
        autofocus: true,
        obscureText: true,
        decoration: const InputDecoration(labelText: 'Password'),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _submit, child: const Text('Delete account')),
      ],
    );
  }
}
