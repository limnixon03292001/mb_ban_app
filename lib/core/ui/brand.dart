import 'package:material_ui/material_ui.dart';

import '../app_name.dart';
import 'app_tokens.dart';

/// The app's mark: a plum rounded square with a mint arch.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size.square(size), painter: _MarkPainter());
  }
}

class _MarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 28;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(unit, unit, 26 * unit, 26 * unit),
        Radius.circular(9 * unit),
      ),
      Paint()..color = AppColors.plum,
    );
    final arch = Path()
      ..moveTo(9 * unit, 20 * unit)
      ..lineTo(9 * unit, 14 * unit)
      ..arcToPoint(
        Offset(19 * unit, 14 * unit),
        radius: Radius.circular(5 * unit),
      )
      ..lineTo(19 * unit, 20 * unit);
    canvas.drawPath(
      arch,
      Paint()
        ..color = AppColors.mint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4 * unit
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => false;
}

/// Mark and name, with an optional round button on the right (e.g. Help).
class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, this.trailing});

  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const BrandMark(),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            appName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.title.copyWith(fontSize: 22, height: 1.2),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// White round icon button with a hairline border (Help on Home).
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 22),
      style: IconButton.styleFrom(
        fixedSize: const Size(44, 44),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.plum,
        side: const BorderSide(color: AppColors.line),
      ),
    );
  }
}
