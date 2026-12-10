import 'package:material_ui/material_ui.dart';

import 'app_tokens.dart';
import 'tone.dart';

/// "Protection is on", "Needs your attention": a dot and words on a tint.
/// Always followed by a sentence explaining it.
class StatusPill extends StatelessWidget {
  const StatusPill(this.label, {super.key, required this.tone});

  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 14, 6),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: tone.dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: AppSpace.xs),
          Flexible(
            child: Text(
              label,
              style: AppText.labelSmall.copyWith(color: tone.foreground),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small status word on the right of a row ("All set", "Needs you").
class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key, required this.tone});

  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: AppText.smallStrong.copyWith(color: tone.foreground),
      ),
    );
  }
}
