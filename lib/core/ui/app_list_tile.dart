import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'app_tokens.dart';

/// An app's real icon (PNG from the device). Without one, a letter tile in
/// one of the design's soft colours, picked from the name so it stays stable.
class AppIcon extends StatelessWidget {
  const AppIcon({super.key, required this.label, this.png, this.size = 40});

  final String label;
  final Uint8List? png;
  final double size;

  static const _tiles = [
    (Color(0xFFFFE1DC), Color(0xFF9B2C1E)),
    (Color(0xFFDCEBFF), Color(0xFF1F4C9C)),
    (Color(0xFFFFF0C7), Color(0xFF7A5200)),
    (Color(0xFFDFF1D6), Color(0xFF2F5F1C)),
    (Color(0xFFFFE3F1), Color(0xFF8E1F5A)),
    (Color(0xFFE2F4F1), Color(0xFF1D5E55)),
    (Color(0xFFE4E1E8), Color(0xFF3F3850)),
  ];

  @override
  Widget build(BuildContext context) {
    final bytes = png;
    final radius = BorderRadius.circular(size * 0.3);
    if (bytes != null) {
      return ClipRRect(
        borderRadius: radius,
        child: Image.memory(
          bytes,
          width: size,
          height: size,
          gaplessPlayback: true,
          fit: BoxFit.cover,
        ),
      );
    }
    final (background, foreground) =
        _tiles[label.codeUnits.fold(0, (a, b) => a + b) % _tiles.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background, borderRadius: radius),
      child: Text(
        _initials(label),
        style: AppText.section.copyWith(
          fontFamily: AppText.headlineFont,
          fontSize: size * 0.42,
          color: foreground,
        ),
      ),
    );
  }

  static String _initials(String label) {
    final words = label.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    return words.take(2).map((w) => w[0].toUpperCase()).join();
  }
}

/// One game in a list: icon, name, an optional detail line, and a button or
/// status on the right.
class GameRow extends StatelessWidget {
  const GameRow({
    super.key,
    required this.icon,
    required this.title,
    this.details = const [],
    this.trailing,
    this.footer,
    this.onTap,
  });

  final Widget icon;
  final String title;

  /// Lines under the name, e.g. the rule and today's use.
  final List<String> details;
  final Widget? trailing;

  /// Under the details, e.g. a link to more settings for this game.
  final Widget? footer;
  final VoidCallback? onTap;

  // [AppIcon]'s default size, so the footer lines up with the name.
  static const _iconSize = 40.0;
  static const _textIndent = 14.0;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  icon,
                  const SizedBox(width: _textIndent),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(title, style: AppText.label),
                        for (final line in details) ...[
                          const SizedBox(height: 2),
                          Text(line, style: AppText.small),
                        ],
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: AppSpace.sm),
                    trailing!,
                  ],
                ],
              ),
              // Below the whole row, lined up with the name, so it gets the
              // full width instead of the narrow column beside the button.
              // On narrow screens or with large text it starts under the icon
              // instead, for room to stay on one line.
              if (footer case final footer?)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final scale = MediaQuery.textScalerOf(context).scale(1);
                    final roomy = constraints.maxWidth / scale >= 300;
                    return Padding(
                      padding: EdgeInsets.only(
                        left: roomy ? _iconSize + _textIndent : 0,
                        top: AppSpace.xs,
                      ),
                      child: footer,
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The design's small buttons: "Block" (filled) and "Unblock" (outlined).
class SmallButton extends StatelessWidget {
  const SmallButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.filled = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    const size = Size(92, 40);
    const padding = EdgeInsets.symmetric(horizontal: 14);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.small),
    );
    final text = AppText.labelSmall;
    return filled
        ? FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              minimumSize: size,
              padding: padding,
              shape: shape,
              textStyle: text,
            ),
            child: Text(label),
          )
        : OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              minimumSize: size,
              padding: padding,
              shape: shape,
              textStyle: text,
            ),
            child: Text(label),
          );
  }
}
