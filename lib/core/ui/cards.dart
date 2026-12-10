import 'package:material_ui/material_ui.dart';

import 'app_tokens.dart';
import 'tone.dart';

/// White card with a hairline border (no shadow). A Material, so rows inside
/// show their tap ripples.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.color = AppColors.surface,
    this.padding = EdgeInsets.zero,
    this.radius = AppRadius.card,
    this.borderColor = AppColors.cardBorder,
    this.borderWidth = 1,
  });

  final Widget child;

  /// White by default; e.g. plum for Strict mode on.
  final Color color;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color borderColor;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: borderColor, width: borderWidth),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// A group of rows in one card, with dividers between them (Settings).
class RowGroup extends StatelessWidget {
  const RowGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: AppRadius.row,
      child: Column(
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0) const Divider(),
            child,
          ],
        ],
      ),
    );
  }
}

/// A tappable row: title, a helper line and something on the right.
class NavRow extends StatelessWidget {
  const NavRow({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.leading,
    this.onTap,
    this.showChevron = true,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget? leading;
  final VoidCallback? onTap;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 16, 14),
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 14)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: AppText.label),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: AppText.small),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: AppSpace.sm),
                trailing!,
              ],
              if (showChevron && onTap != null) ...[
                const SizedBox(width: AppSpace.xs),
                const Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: AppColors.muted,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Heading above a group of rows ("Protection", "This phone").
class GroupLabel extends StatelessWidget {
  const GroupLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: AppSpace.xxs, bottom: AppSpace.xs),
      child: Text(
        text,
        style: AppText.labelSmall
            .weight(FontWeight.w700)
            .copyWith(color: AppColors.body),
      ),
    );
  }
}

/// A short note on a tint: a tip (mint) or something to know (amber/stone).
class NoteCard extends StatelessWidget {
  const NoteCard({
    super.key,
    required this.text,
    this.tone = Tone.protected,
    this.icon = Icons.info_outline,
  });

  final String text;
  final Tone tone;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final background = tone == Tone.protected
        ? AppColors.mintTint
        : tone.background;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 18, color: tone.foreground),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: AppText.body.copyWith(
                fontSize: 14,
                height: 1.45,
                color: tone.foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Numbered circle for steps; a tick when done.
class StepNumber extends StatelessWidget {
  const StepNumber({
    super.key,
    required this.number,
    this.done = false,
    this.current = false,
    this.size = 32,
  });

  final int number;
  final bool done;
  final bool current;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (Color background, Color foreground) = done
        ? (AppColors.mint, AppColors.mintInk)
        : current
        ? (AppColors.plum, AppColors.surface)
        : (AppColors.lilac, AppColors.plum);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: done
          ? Icon(Icons.check_rounded, size: size * 0.56, color: foreground)
          : Text(
              '$number',
              style: AppText.labelSmall
                  .weight(FontWeight.w700)
                  .copyWith(fontSize: size * 0.46, color: foreground),
            ),
    );
  }
}

/// Two buttons side by side, stacked when the screen (or text size) is too
/// narrow for both labels.
class ButtonPair extends StatelessWidget {
  const ButtonPair({super.key, required this.first, required this.second});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        if (constraints.maxWidth / textScale < 330) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [first, const SizedBox(height: 10), second],
          );
        }
        return Row(
          children: [
            Expanded(child: first),
            const SizedBox(width: 10),
            Expanded(child: second),
          ],
        );
      },
    );
  }
}

/// "Minecraft is now blocked." with Undo: every change answers back.
void showChangeToast(
  BuildContext context,
  String text, {
  VoidCallback? onUndo,
  IconData icon = Icons.check_rounded,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.toastIcon),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.labelSmall
                    .weight(FontWeight.w500)
                    .copyWith(color: AppColors.surface),
              ),
            ),
          ],
        ),
        action: onUndo == null
            ? null
            : SnackBarAction(label: 'Undo', onPressed: onUndo),
        showCloseIcon: true,
        closeIconColor: AppColors.toastAction,
        duration: const Duration(seconds: 3),
        // Flutter keeps a snackbar with an action on screen until tapped while
        // any accessibility service runs, and this app always runs one. A short
        // confirmation should still go away by itself; Undo and ✕ remain.
        persist: false,
        padding: const EdgeInsetsDirectional.only(start: 14),
        margin: const EdgeInsets.fromLTRB(
          AppSpace.md,
          0,
          AppSpace.md,
          AppSpace.sm,
        ),
      ),
    );
}
