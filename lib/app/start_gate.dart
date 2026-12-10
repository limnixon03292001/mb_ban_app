import 'package:material_ui/material_ui.dart';

import '../core/ui/brand.dart';
import '../features/onboarding/presentation/intro_screen.dart';
import '../features/onboarding/presentation/setup_screen.dart';
import 'app_dependencies.dart';
import 'home_shell.dart';

enum _Stage { loading, intro, setup, main }

/// First launch: introduction → setup guide → main app. Afterwards straight to
/// the main app. Whether onboarding was completed is saved natively, with the
/// rest of the configuration.
class StartGate extends StatefulWidget {
  const StartGate({super.key, required this.deps});

  final AppDependencies deps;

  @override
  State<StartGate> createState() => _StartGateState();
}

class _StartGateState extends State<StartGate> {
  _Stage _stage = _Stage.loading;

  AppDependencies get _deps => widget.deps;

  @override
  void initState() {
    super.initState();
    _decide();
  }

  Future<void> _decide() async {
    // Premium and the account load alongside; the UI doesn't wait for them.
    _deps.premiumController.start();
    await _deps.blockingController.load();
    if (!mounted) return;
    final completed = _deps.blockingController.config.onboardingCompleted;
    // If the config can't be read, don't trap the parent in onboarding.
    final failed = _deps.blockingController.error != null;
    setState(() => _stage = completed || failed ? _Stage.main : _Stage.intro);
  }

  @override
  Widget build(BuildContext context) {
    final Widget child = switch (_stage) {
      _Stage.loading => const Scaffold(
        key: ValueKey('loading'),
        body: Center(child: BrandMark(size: 56)),
      ),
      _Stage.intro => IntroScreen(
        key: const ValueKey('intro'),
        onDone: () => setState(() => _stage = _Stage.setup),
      ),
      _Stage.setup => SetupScreen(
        key: const ValueKey('setup'),
        blocking: _deps.blockingController,
        permissions: _deps.permissionsController,
        onChooseGames: () => chooseApps(context, _deps),
        onFinished: () => setState(() => _stage = _Stage.main),
        firstRun: true,
      ),
      _Stage.main => HomeShell(key: const ValueKey('main'), deps: _deps),
    };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: child,
    );
  }
}
