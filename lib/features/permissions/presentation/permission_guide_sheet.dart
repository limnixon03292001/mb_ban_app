import 'package:material_ui/material_ui.dart';

import '../../../core/app_name.dart';
import '../../../core/ui/app_tokens.dart';
import '../../../core/ui/cards.dart';
import '../../../core/ui/tone.dart';
import '../domain/permission_status.dart';
import 'permissions_controller.dart';

import 'dart:math' as math;

/// The Android permissions the app asks a parent to switch on.
enum PhonePermission {
  /// Accessibility service: notices a blocked game and closes it.
  closeGames,

  /// Usage access: measures game time for daily limits.
  countTime,

  /// Notifications: "closes in 5 min" warnings that stay in the shade.
  notifications;

  /// What it does, in plain words.
  String get title => switch (this) {
    closeGames => 'Close a blocked game',
    countTime => 'Count time spent in games',
    notifications => 'Warn before a game closes',
  };

  /// Android's own name, so it can be found in phone settings.
  String get androidName => switch (this) {
    closeGames => 'Called “Accessibility” in Android',
    countTime => 'Called “Usage access” in Android',
    notifications => 'Called “Notifications” in Android',
  };

  /// What else depends on it, if that isn't obvious from [title].
  String? get note => switch (this) {
    closeGames => null,
    countTime => 'For time limits and your PIN.',
    notifications => 'At 5 minutes and 1 minute left.',
  };

  /// [androidName] and [note] as one line under the title.
  String get subtitle => switch (note) {
    final note? => '$androidName. $note',
    null => androidName,
  };

  bool isOn(PermissionStatus status) => switch (this) {
    closeGames => status.canBlock,
    countTime => status.usageAccessGranted,
    notifications => status.notificationsAllowed,
  };
}

/// Step-by-step help for switching one permission on in phone settings.
/// Updates itself (and says so) once the permission is on.
///
/// Notifications need no guide: Android asks with its own dialog (or opens the
/// app's notification settings once it no longer does).
Future<void> showPermissionGuide(
  BuildContext context, {
  required PhonePermission permission,
  required PermissionsController controller,
}) {
  if (permission == PhonePermission.notifications) {
    return controller.requestNotifications();
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) =>
        _PermissionGuide(permission: permission, controller: controller),
  );
}

class _PermissionGuide extends StatefulWidget {
  const _PermissionGuide({required this.permission, required this.controller});

  final PhonePermission permission;
  final PermissionsController controller;

  @override
  State<_PermissionGuide> createState() => _PermissionGuideState();
}

class _PermissionGuideState extends State<_PermissionGuide> {
  // Coming back from phone settings: check whether it is on now.
  late final AppLifecycleListener _lifecycleListener = AppLifecycleListener(
    onResume: widget.controller.refresh,
  );
  bool _showHelp = false;

  @override
  void initState() {
    super.initState();
    _lifecycleListener; // Initialise the lazy listener.
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  PhonePermission get _permission => widget.permission;

  String get _title => switch (_permission) {
    PhonePermission.closeGames => 'Let the app close blocked games',
    PhonePermission.countTime => 'Let the app count game time',
    PhonePermission.notifications => 'Let the app send warnings',
  };

  /// The entry to look for in the phone's list.
  String get _listName => switch (_permission) {
    PhonePermission.closeGames => AndroidLabels.accessibilityService,
    PhonePermission.countTime ||
    PhonePermission.notifications => AndroidLabels.app,
  };

  void _openSettings() => switch (_permission) {
    PhonePermission.closeGames => widget.controller.openAccessibilitySettings(),
    PhonePermission.countTime => widget.controller.openUsageAccessSettings(),
    PhonePermission.notifications => widget.controller.requestNotifications(),
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final isOn = _permission.isOn(widget.controller.status);
        final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
        final extraBottom = math.max(bottomInset, AppSpace.lg);

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppSpace.edge,
            0,
            AppSpace.edge,
            AppSpace.edge + extraBottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_title, style: AppText.title),
              const SizedBox(height: 18),
              _SettingsPreview(highlighted: _listName, permission: _permission),
              const SizedBox(height: 18),
              ..._steps(),
              const SizedBox(height: AppSpace.md),
              if (isOn)
                const NoteCard(
                  text: 'It’s on. You can close this.',
                  icon: Icons.check_circle_outline,
                )
              else
                const NoteCard(
                  text:
                      'When it’s on, press Back. The app will see the change '
                      'and tick this step off for you.',
                  icon: Icons.check_rounded,
                ),
              if (_showHelp && !isOn) ...[
                const SizedBox(height: AppSpace.sm),
                _HelpCard(
                  permission: _permission,
                  controller: widget.controller,
                ),
              ],
              const SizedBox(height: AppSpace.edge),
              if (isOn)
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done'),
                )
              else ...[
                FilledButton(
                  onPressed: _openSettings,
                  child: const Text('Open phone settings'),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => setState(() => _showHelp = !_showHelp),
                  child: Text(_showHelp ? 'Hide help' : 'I can’t find it'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  List<Widget> _steps() {
    final third = switch (_permission) {
      PhonePermission.closeGames => [
        const TextSpan(text: 'Switch it on, then tap '),
        const TextSpan(text: 'Allow', style: _strong),
        const TextSpan(text: '.'),
      ],
      PhonePermission.countTime => [
        const TextSpan(text: 'Switch on '),
        const TextSpan(text: 'Permit usage access', style: _strong),
        const TextSpan(text: '.'),
      ],
      PhonePermission.notifications => [
        const TextSpan(text: 'Switch on '),
        const TextSpan(text: 'Allow notifications', style: _strong),
        const TextSpan(text: '.'),
      ],
    };
    final steps = [
      [
        const TextSpan(text: 'Tap '),
        const TextSpan(text: 'Open phone settings', style: _strong),
        const TextSpan(text: ' below.'),
      ],
      [
        const TextSpan(text: 'Find '),
        TextSpan(text: _listName, style: _strong),
        const TextSpan(text: ' in the list.'),
        if (_permission == PhonePermission.closeGames) ...[
          const TextSpan(text: ' It may be under '),
          const TextSpan(text: 'Installed apps', style: _strong),
          const TextSpan(text: ' or '),
          const TextSpan(text: 'Downloaded apps', style: _strong),
          const TextSpan(text: '.'),
        ],
      ],
      third,
    ];
    return [
      for (final (i, spans) in steps.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StepNumber(number: i + 1, size: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text.rich(
                    TextSpan(children: spans),
                    style: AppText.body.copyWith(height: 1.45),
                  ),
                ),
              ),
            ],
          ),
        ),
    ];
  }

  static const _strong = TextStyle(fontWeight: FontWeight.w700);
}

/// A picture of the phone's settings list with our entry highlighted, so the
/// parent knows what to look for.
class _SettingsPreview extends StatelessWidget {
  const _SettingsPreview({required this.highlighted, required this.permission});

  final String highlighted;
  final PhonePermission permission;

  @override
  Widget build(BuildContext context) {
    final (before, after) = switch (permission) {
      PhonePermission.closeGames => ('TalkBack', 'Select to Speak'),
      PhonePermission.countTime => ('Digital Wellbeing', 'Google Play Store'),
      PhonePermission.notifications => ('Calendar', 'Camera'),
    };
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.panel,
          borderRadius: BorderRadius.circular(AppRadius.row),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'What you’ll see in phone settings',
              style: AppText.smallStrong.copyWith(color: AppColors.body),
            ),
            const SizedBox(height: 10),
            _FakeRow(label: before, dimmed: true),
            const SizedBox(height: 10),
            _FakeRow(label: highlighted, dimmed: false),
            const SizedBox(height: 10),
            _FakeRow(label: after, dimmed: true),
          ],
        ),
      ),
    );
  }
}

class _FakeRow extends StatelessWidget {
  const _FakeRow({required this.label, required this.dimmed});

  final String label;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: dimmed ? null : Border.all(color: Tone.protected.dot, width: 3),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: dimmed ? const Color(0xFFE4E1E8) : AppColors.plum,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: dimmed
                  ? AppText.body.copyWith(fontSize: 14, color: AppColors.body)
                  : AppText.label
                        .weight(FontWeight.w700)
                        .copyWith(fontSize: 15),
            ),
          ),
          Container(
            width: 40,
            height: 22,
            alignment: dimmed ? Alignment.centerLeft : Alignment.centerRight,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: dimmed ? AppColors.switchOff : Tone.protected.dot,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Container(
              width: 18,
              height: 18,
              decoration: const BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
    return dimmed ? Opacity(opacity: 0.6, child: row) : row;
  }
}

/// "I can't find it": the usual reasons, with a way forward for each.
class _HelpCard extends StatelessWidget {
  const _HelpCard({required this.permission, required this.controller});

  final PhonePermission permission;
  final PermissionsController controller;

  @override
  Widget build(BuildContext context) {
    final text = switch (permission) {
      PhonePermission.closeGames =>
        'Is the switch greyed out, with a “Restricted setting” message? '
            'Android does this for apps installed from a file. Open App info, '
            'tap ⋮ (top right), choose “Allow restricted settings”, then try '
            'again.',
      PhonePermission.countTime =>
        'On some phones it is under Settings › Apps › Special app access › '
            'Usage access. Look for “${AndroidLabels.app}”.',
      PhonePermission.notifications =>
        'On some phones it is under Settings › Notifications › App '
            'notifications. Look for “${AndroidLabels.app}”.',
    };
    return AppCard(
      radius: AppRadius.row,
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(text, style: AppText.body.copyWith(fontSize: 15, height: 1.45)),
          if (permission == PhonePermission.closeGames) ...[
            const SizedBox(height: AppSpace.sm),
            OutlinedButton(
              onPressed: controller.openAppDetailsSettings,
              child: const Text('Open App info'),
            ),
          ],
        ],
      ),
    );
  }
}
