import 'package:material_ui/material_ui.dart';

import '../../../core/ui/app_list_tile.dart';
import '../../../core/ui/app_tokens.dart';
import '../../../core/ui/brand.dart';
import '../../../core/ui/pills.dart';
import '../../../core/ui/tone.dart';

/// First launch: three short pages that say what the app is for, then the
/// setup guide ([onDone]).
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  final _pageController = PageController();
  int _page = 0;

  static const _pages = [
    _IntroPage(
      title: 'Help your child find a healthy balance with games.',
      body:
          'Set simple, friendly limits for games like Roblox and Minecraft, '
          'right on your child’s phone.',
      visual: _BalanceVisual(),
    ),
    _IntroPage(
      title: 'Block games, or allow them at the right times.',
      body:
          'Choose which games to block, allow some after homework, or set a '
          'daily time limit. A gentle 5-minute warning comes before time runs '
          'out.',
      visual: _RulesVisual(),
    ),
    _IntroPage(
      title: 'Clear limits, set with care.',
      body:
          'Limits work best when kids know about them. You can change '
          'anything at any time, your child sees a calm screen, not a '
          'punishment, and everything stays on this phone.',
      visual: _TogetherVisual(),
    ),
  ];

  bool get _isLast => _page == _pages.length - 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _next() {
    if (_isLast) {
      widget.onDone();
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.edge,
                AppSpace.xs,
                AppSpace.xs,
                0,
              ),
              child: Row(
                children: [
                  const BrandMark(),
                  const Spacer(),
                  // Keeps its space on the last page so nothing jumps.
                  Visibility.maintain(
                    visible: !_isLast,
                    child: TextButton(
                      onPressed: widget.onDone,
                      child: const Text('Skip'),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (page) => setState(() => _page = page),
                children: _pages,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.edge,
                AppSpace.xs,
                AppSpace.edge,
                AppSpace.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Dots(count: _pages.length, current: _page),
                  const SizedBox(height: AppSpace.lg),
                  FilledButton(
                    onPressed: _next,
                    child: Text(_isLast ? 'Set up protection' : 'Next'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IntroPage extends StatelessWidget {
  const _IntroPage({
    required this.title,
    required this.body,
    required this.visual,
  });

  final String title;
  final String body;
  final Widget visual;

  @override
  Widget build(BuildContext context) {
    // Scrolls on short screens or with large text instead of overflowing.
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.edge),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpace.md),
              SizedBox(
                height: (constraints.maxHeight * 0.42).clamp(160.0, 280.0),
                child: FittedBox(child: visual),
              ),
              const SizedBox(height: AppSpace.xl),
              Text(title, style: AppText.headline),
              const SizedBox(height: AppSpace.sm),
              Text(body, style: AppText.lead),
              const SizedBox(height: AppSpace.md),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Page ${current + 1} of $count',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: i == current ? 24 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == current ? AppColors.plum : AppColors.track,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }
}

// Illustrations: built from the app's own pieces. Each is a fixed 300×240
// scene, scaled to the available space by FittedBox.

class _Scene extends StatelessWidget {
  const _Scene({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: 300,
        height: 240,
        child: Stack(alignment: Alignment.center, children: children),
      ),
    );
  }
}

class _Circle extends StatelessWidget {
  const _Circle({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 180,
      height: 180,
      decoration: const BoxDecoration(
        color: AppColors.lilac,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 84, color: AppColors.plum),
    );
  }
}

class _BalanceVisual extends StatelessWidget {
  const _BalanceVisual();

  @override
  Widget build(BuildContext context) {
    return const _Scene(
      children: [
        _Circle(icon: Icons.sports_esports_outlined),
        Positioned(
          left: 30,
          top: 24,
          child: AppIcon(label: 'Roblox', size: 48),
        ),
        Positioned(
          right: 28,
          top: 48,
          child: AppIcon(label: 'Minecraft', size: 44),
        ),
        Positioned(
          bottom: 6,
          child: StatusPill('Protection is on', tone: Tone.protected),
        ),
      ],
    );
  }
}

class _RulesVisual extends StatelessWidget {
  const _RulesVisual();

  @override
  Widget build(BuildContext context) {
    // Sized by its content (not a fixed scene), so it never overflows; the
    // page's FittedBox scales it to the space available.
    return ExcludeSemantics(
      child: SizedBox(
        width: 300,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _miniRow('Roblox', 'Always blocked', Icons.lock_outline),
                  const Divider(indent: 16, endIndent: 16),
                  _miniRow('Minecraft', '1 h a day', Icons.schedule),
                  const Divider(indent: 16, endIndent: 16),
                  _miniRow('Brawl Stars', 'Weekends', Icons.event_outlined),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.toast,
                borderRadius: BorderRadius.circular(AppRadius.button),
              ),
              child: Text(
                'Minecraft closes in 5 min',
                style: AppText.labelSmall.copyWith(color: AppColors.surface),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _miniRow(String name, String rule, IconData icon) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Row(
      children: [
        AppIcon(label: name, size: 34),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.label.copyWith(fontSize: 15),
          ),
        ),
        Icon(icon, size: 16, color: AppColors.muted),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            rule,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.small,
          ),
        ),
      ],
    ),
  );
}

class _TogetherVisual extends StatelessWidget {
  const _TogetherVisual();

  @override
  Widget build(BuildContext context) {
    return _Scene(
      children: [
        const _Circle(icon: Icons.family_restroom),
        Positioned(
          right: 14,
          top: 30,
          child: Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              color: AppColors.mint,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.favorite_outline,
              color: AppColors.mintInk,
              size: 26,
            ),
          ),
        ),
        Positioned(
          bottom: 6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.button),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Text(
              '“Taking a break is a power move.”',
              style: AppText.labelSmall.copyWith(color: AppColors.body),
            ),
          ),
        ),
      ],
    );
  }
}
