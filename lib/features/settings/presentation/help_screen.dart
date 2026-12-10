import 'package:material_ui/material_ui.dart';

import '../../../core/platform/app_platform.dart';
import '../../../core/ui/app_tokens.dart';
import '../../../core/ui/cards.dart';

/// "Questions and answers": honest, short answers for parents.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const _android = [
    (
      'How does blocking work?',
      'When your child opens a blocked game, the app closes it and shows a '
          'calm screen instead. It only checks which app is open. It doesn’t '
          'read messages, photos or what is on the screen.',
    ),
    (
      'Can my child get around it?',
      'Without a parent PIN, someone who knows phones well could switch the '
          'protection off in Settings or uninstall the app. Turn on Strict '
          'mode (Settings › Parent PIN) to lock Settings and uninstalling. '
          'No app can make a phone fully tamper-proof, so talking about the '
          'limits together still matters most.',
    ),
    (
      'Why did blocking stop working?',
      'Phone updates or battery savers sometimes switch the accessibility '
          'permission off. Home tells you when this happens, with a button '
          'to fix it.',
    ),
    (
      'How do time limits work?',
      'Open a game in Games to allow it on certain days or hours, or for a '
          'set time per day. Your child sees a 5-minute warning before a game '
          'closes. Time limits need “Usage access” (Phone permissions).',
    ),
    (
      'I forgot the parent PIN.',
      'In Settings › Parent PIN, tap “Forgot PIN?”. You confirm with this '
          'phone’s screen lock, wait 24 hours, then confirm again. The wait '
          'stops a quick bypass by someone who knows the screen lock.',
    ),
    (
      'Is anything sent to the internet?',
      'No. The list of apps on this phone and all your settings stay on this '
          'phone.',
    ),
  ];

  static const _ios = [
    (
      'How does blocking work?',
      'The app uses Apple’s Screen Time. A blocked game shows Apple’s '
          'blocking screen. Apple doesn’t let apps see which games are '
          'installed, so you choose them in Apple’s list.',
    ),
    (
      'Is anything sent to the internet?',
      'No. Apple keeps your choices on this device.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final items = isIOS ? _ios : _android;
    return Scaffold(
      appBar: AppBar(title: const Text('Questions and answers')),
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
            AppCard(
              radius: AppRadius.row,
              child: Column(
                children: [
                  for (final (i, (question, answer)) in items.indexed) ...[
                    if (i > 0) const Divider(),
                    Theme(
                      // No extra lines around expanded tiles.
                      data: Theme.of(context)
                          .copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        title: Text(question, style: AppText.label),
                        tilePadding: const EdgeInsets.symmetric(horizontal: 18),
                        childrenPadding: const EdgeInsets.fromLTRB(
                          18,
                          0,
                          18,
                          AppSpace.md,
                        ),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        iconColor: AppColors.plum,
                        collapsedIconColor: AppColors.muted,
                        children: [
                          Text(
                            answer,
                            style: AppText.body.copyWith(
                              fontSize: 15,
                              height: 1.5,
                              color: AppColors.body,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
