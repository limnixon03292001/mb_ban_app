import 'package:material_ui/material_ui.dart';

import '../../../core/ui/app_list_tile.dart';
import '../../../core/ui/app_tokens.dart';
import '../../../core/ui/cards.dart';
import '../../../core/ui/tone.dart';
import '../../app_blocking/presentation/blocking_controller.dart';
import '../../games/data/game_catalog_repository.dart';
import '../../games/domain/game_catalog.dart';
import '../../subscription/presentation/premium_scope.dart';
import '../data/installed_apps_repository.dart';
import '../domain/installed_app.dart';
import 'installed_apps_controller.dart';

/// "Choose apps to block" (Android): every app on this phone, games first.
/// Nothing is picked automatically; the parent chooses and taps "Block N".
/// Pops with `true` when something was saved.
class InstalledAppsScreen extends StatefulWidget {
  const InstalledAppsScreen({
    super.key,
    required this.repository,
    required this.catalogRepository,
    required this.blockingController,
  });

  final InstalledAppsRepository repository;
  final GameCatalogRepository catalogRepository;
  final BlockingController blockingController;

  @override
  State<InstalledAppsScreen> createState() => _InstalledAppsScreenState();
}

class _InstalledAppsScreenState extends State<InstalledAppsScreen> {
  late final InstalledAppsController _controller = InstalledAppsController(
    widget.repository,
    widget.catalogRepository,
    blockedPackages: widget.blockingController.config.blockedPackages,
  );

  // Kept here, not in the field: the intro above the field disappears once
  // the parent types, and the field must stay the same one (text, focus,
  // keyboard) while it moves up the list.
  final _search = TextEditingController();
  final _searchFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.load();
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    // Normally checked while ticking; this also covers anything picked before
    // Premium ended.
    final adding = _controller.selectedCount;
    if (adding > 0 &&
        !await canBlockMore(
          context,
          blockedCount: _controller.packagesToBlock.length - adding,
          adding: adding,
        )) {
      return;
    }
    if (!mounted) return;
    final saved = await widget.blockingController.saveBlockedPackages(
      _controller.packagesToBlock,
    );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context, true);
    } else {
      showChangeToast(
        context,
        'Could not save: ${widget.blockingController.error}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final ready = !_controller.isLoading && _controller.error == null;
        return Scaffold(
          appBar: AppBar(title: const Text('Choose apps')),
          body: SafeArea(bottom: false, child: _buildBody()),
          bottomNavigationBar: ready
              ? _BlockBar(controller: _controller, onBlock: _save)
              : null,
        );
      },
    );
  }

  Widget _buildBody() {
    if (_controller.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    final error = _controller.error;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.edge),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Could not load the apps on this phone:\n$error',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpace.sm),
              FilledButton(
                onPressed: _controller.load,
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    final known = _controller.knownGames;
    final other = _controller.otherGames;
    final apps = _controller.otherApps;
    final hidden = _controller.hiddenOtherAppCount;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.edge,
        AppSpace.xxs,
        AppSpace.edge,
        AppSpace.edge,
      ),
      children: [
        // Hidden while searching, so results fit above the keyboard.
        if (!_controller.isSearching) ...[
          Text(
            '${_controller.checkedAppCount} apps on this phone. We list games '
            'first, from our list of popular games and each app’s own '
            'category. Nothing is blocked until you choose.',
            style: AppText.lead.copyWith(fontSize: 15),
          ),
          const SizedBox(height: AppSpace.md),
        ],
        TextField(
          // The list matches its items by key, so this stays the same field
          // when the intro above it is hidden.
          key: const ValueKey('search-apps'),
          controller: _search,
          focusNode: _searchFocus,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Search apps',
          ),
          onChanged: _controller.search,
        ),
        const SizedBox(height: AppSpace.sm),
        Row(
          children: [Expanded(child: _FilterChips(controller: _controller))],
        ),
        if (!_controller.allGamesSelected && _controller.allGames.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _selectAllGames(context, _controller),
              icon: const Icon(Icons.done_all, size: 20),
              label: const Text('Select all games'),
            ),
          ),
        if (known.isEmpty && other.isEmpty && apps.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xl),
            child: Center(child: Text('No apps found', style: AppText.lead)),
          ),
        ..._section(
          title: 'Popular games',
          caption: 'From our list of games popular with kids',
          apps: known,
          source: GameSource.catalog,
        ),
        ..._section(
          title: 'Other games',
          caption: 'These apps call themselves games. Some may not be.',
          apps: other,
          source: GameSource.category,
        ),
        ..._section(
          title: 'Other apps',
          caption: 'Not identified as games',
          apps: apps,
          source: null,
        ),
        if (hidden > 0)
          TextButton(
            onPressed: _controller.showAllOtherApps,
            child: Text('Show all ${apps.length + hidden} other apps'),
          ),
      ],
    );
  }

  List<Widget> _section({
    required String title,
    required String caption,
    required List<InstalledApp> apps,
    required GameSource? source,
  }) {
    if (apps.isEmpty) return const [];
    final stats = _controller.sectionStats(source);
    return [
      const SizedBox(height: AppSpace.lg),
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: Text(title, style: AppText.section)),
          Text(
            stats.blocked == 0
                ? '${stats.total}'
                : '${stats.blocked} of ${stats.total} blocked',
            style: AppText.small,
          ),
        ],
      ),
      Text(caption, style: AppText.small),
      const SizedBox(height: AppSpace.xs),
      AppCard(
        radius: AppRadius.row,
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            for (final app in apps)
              _AppChoiceRow(app: app, controller: _controller),
          ],
        ),
      ),
    ];
  }
}

class _AppChoiceRow extends StatelessWidget {
  const _AppChoiceRow({required this.app, required this.controller});

  final InstalledApp app;
  final InstalledAppsController controller;

  @override
  Widget build(BuildContext context) {
    final blocked = controller.isBlocked(app.packageName);
    final selected = controller.isSelected(app.packageName);
    final source = controller.sourceOf(app);
    final details = [
      ?controller.catalogNameFor(app),
      switch (source) {
        GameSource.catalog => 'Known game',
        GameSource.category => 'Says it’s a game',
        null when selected => 'Added by you',
        null => app.isSystemApp ? 'Came with the phone' : null,
      },
    ].nonNulls.toList();
    return GameRow(
      icon: AppIcon(label: app.label, png: app.icon),
      title: app.label,
      details: details,
      onTap: blocked
          ? null
          : () => _toggle(context, controller, app.packageName),
      trailing: blocked
          ? Text(
              'Blocked',
              style: AppText.smallStrong.copyWith(color: Tone.brand.foreground),
            )
          : Checkbox(
              value: selected,
              onChanged: (_) => _toggle(context, controller, app.packageName),
              semanticLabel: 'Select ${app.label}',
            ),
    );
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.controller});

  final InstalledAppsController controller;

  @override
  Widget build(BuildContext context) {
    final chips = [
      (AppFilter.all, 'All'),
      (AppFilter.games, 'Games ${controller.allGames.length}'),
      (AppFilter.others, 'Other apps ${controller.otherAppCount}'),
    ];
    return Wrap(
      spacing: AppSpace.xs,
      runSpacing: AppSpace.xs,
      children: [
        for (final (filter, label) in chips)
          ChoiceChip(
            label: Text(label),
            selected: controller.filter == filter,
            showCheckmark: false,
            selectedColor: AppColors.plum,
            labelStyle: AppText.labelSmall.copyWith(
              color: controller.filter == filter
                  ? AppColors.surface
                  : AppColors.ink,
            ),
            onSelected: (_) => controller.setFilter(filter),
          ),
      ],
    );
  }
}

/// "3 selected · Block 3 games", fixed at the bottom (above system bars).
class _BlockBar extends StatelessWidget {
  const _BlockBar({required this.controller, required this.onBlock});

  final InstalledAppsController controller;
  final VoidCallback onBlock;

  @override
  Widget build(BuildContext context) {
    final count = controller.selectedCount;
    final noun = controller.selectionIncludesOtherApps
        ? (count == 1 ? 'app' : 'apps')
        : (count == 1 ? 'game' : 'games');
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.md), // or e.g. 12.0
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(
            AppSpace.edge,
            AppSpace.sm,
            AppSpace.edge,
            AppSpace.sm,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final summary = Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$count selected', style: AppText.section),
                  Text('You can undo this any time', style: AppText.small),
                ],
              );
              final button = FilledButton(
                onPressed: count == 0 ? null : onBlock,
                child: Text(
                  count == 0 ? 'Select to block' : 'Block $count $noun',
                  overflow: TextOverflow.ellipsis,
                ),
              );
              // Narrow screen or large text: the button gets its own line.
              final textScale = MediaQuery.textScalerOf(context).scale(1);
              if (constraints.maxWidth / textScale < 360) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [summary, const SizedBox(height: 10), button],
                );
              }
              return Row(
                children: [
                  Flexible(child: summary),
                  const SizedBox(width: AppSpace.md),
                  Expanded(child: button),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Ticking one more app than the free version allows opens the paywall first.
Future<void> _toggle(
  BuildContext context,
  InstalledAppsController controller,
  String packageName,
) async {
  if (!controller.isSelected(packageName) &&
      !await canBlockMore(
        context,
        blockedCount: controller.packagesToBlock.length,
      )) {
    return;
  }
  controller.toggle(packageName);
}

Future<void> _selectAllGames(
  BuildContext context,
  InstalledAppsController controller,
) async {
  final adding = controller.allGames
      .where(
        (app) =>
            !controller.isBlocked(app.packageName) &&
            !controller.isSelected(app.packageName),
      )
      .length;
  if (!await canBlockMore(
    context,
    blockedCount: controller.packagesToBlock.length,
    adding: adding,
  )) {
    return;
  }
  controller.selectAllGames();
}
