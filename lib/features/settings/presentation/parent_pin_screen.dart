import 'package:material_ui/material_ui.dart';

import '../../../core/ui/app_tokens.dart';
import '../../app_blocking/presentation/blocking_controller.dart';
import '../../app_blocking/presentation/widgets/strict_mode_card.dart';

/// "Parent PIN": Strict mode, the parent PIN and the forgotten-PIN reset.
class ParentPinScreen extends StatelessWidget {
  const ParentPinScreen({super.key, required this.blocking});

  final BlockingController blocking;

  @override
  Widget build(BuildContext context) {
    // A wrong PIN is said here; leaving, it shouldn't follow to Home or Games.
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) blocking.clearError();
      },
      child: _screen(context),
    );
  }

  Widget _screen(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Parent PIN')),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: blocking,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.edge,
              AppSpace.xxs,
              AppSpace.edge,
              AppSpace.edge,
            ),
            children: [
              Text(
                'With a PIN, only you can change what is blocked, pause '
                'blocking or remove the app.',
                style: AppText.lead,
              ),
              const SizedBox(height: AppSpace.lg),
              StrictModeCard(controller: blocking),
              if (blocking.error case final error?)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.sm),
                  child: Text(
                    error,
                    style: AppText.small.copyWith(
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
