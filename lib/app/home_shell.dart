import 'package:material_ui/material_ui.dart';

import '../core/platform/app_platform.dart';
import '../features/app_blocking/presentation/dashboard_screen.dart';
import '../features/onboarding/presentation/setup_screen.dart';
import '../features/schedules/presentation/games_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import 'app_dependencies.dart';
import 'app_routes.dart';

/// Opens the full app list to choose apps to block (Android) or Apple's
/// picker (iOS), then reloads what changed.
Future<void> chooseApps(BuildContext context, AppDependencies deps) async {
  if (isIOS) {
    await deps.blockingController.pickApps();
    return;
  }
  final saved = await Navigator.pushNamed(context, AppRoutes.chooseApps);
  if (saved != true) return;
  await Future.wait([
    deps.blockingController.load(),
    deps.schedulesController.load(),
    // The chooser re-read the app list; recount the games found.
    deps.detectedGamesController.load(),
  ]);
}

/// Home / Games / Settings: three tabs, one level deep.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.deps});

  final AppDependencies deps;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  // Permissions, usage and block statistics change outside our app (system
  // Settings, the accessibility service), so reload whenever the user returns.
  late final AppLifecycleListener _lifecycleListener = AppLifecycleListener(
    onResume: _refresh,
  );

  AppDependencies get _deps => widget.deps;

  @override
  void initState() {
    super.initState();
    _lifecycleListener; // Initialise the lazy listener.
    // After the first frame: loading notifies listeners, which must not
    // happen while widgets (e.g. the previous onboarding screen) are building.
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
    if (!isIOS) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _deps.detectedGamesController.load(),
      );
    }
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await Future.wait([
      _deps.blockingController.load(),
      _deps.premiumController.refresh(),
      _deps.permissionsController.refresh(),
      if (!isIOS) _deps.schedulesController.load(),
    ]);
  }

  /// "Check again": re-read the installed apps too.
  Future<void> _checkAgain() async {
    await Future.wait([
      _refresh(),
      if (!isIOS) _deps.detectedGamesController.load(refresh: true),
    ]);
  }

  void _openPermissions() =>
      Navigator.pushNamed(context, AppRoutes.permissions);

  void _runSetup() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (context) => SetupScreen(
        blocking: _deps.blockingController,
        permissions: _deps.permissionsController,
        onChooseGames: () => chooseApps(context, _deps),
        onFinished: () => Navigator.pop(context),
      ),
    ),
  );

  void _selectTab(int tab) {
    setState(() => _tab = tab);
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          DashboardScreen(
            blocking: _deps.blockingController,
            permissions: _deps.permissionsController,
            schedules: _deps.schedulesController,
            detectedGames: _deps.detectedGamesController,
            onRefresh: _checkAgain,
            onManageGames: () =>
                isIOS ? chooseApps(context, _deps) : _selectTab(1),
            onOpenPermissions: _openPermissions,
          ),
          GamesScreen(
            schedules: _deps.schedulesController,
            blocking: _deps.blockingController,
            permissions: _deps.permissionsController,
            detectedGames: _deps.detectedGamesController,
            onChooseApps: () => chooseApps(context, _deps),
            onCheckAgain: _checkAgain,
          ),
          SettingsScreen(
            blocking: _deps.blockingController,
            permissions: _deps.permissionsController,
            onOpenPermissions: _openPermissions,
            onRunSetup: _runSetup,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.sports_esports_outlined),
            selectedIcon: Icon(Icons.sports_esports),
            label: 'Games',
          ),
          NavigationDestination(icon: Icon(Icons.tune), label: 'Settings'),
        ],
      ),
    );
  }
}
