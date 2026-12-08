import 'package:material_ui/material_ui.dart';

import '../../app_blocking/presentation/blocking_controller.dart';
import '../data/installed_apps_repository.dart';
import '../domain/installed_app.dart';
import 'installed_apps_controller.dart';

class InstalledAppsScreen extends StatefulWidget {
  const InstalledAppsScreen({
    super.key,
    required this.repository,
    required this.blockingController,
  });

  final InstalledAppsRepository repository;
  final BlockingController blockingController;

  @override
  State<InstalledAppsScreen> createState() => _InstalledAppsScreenState();
}

class _InstalledAppsScreenState extends State<InstalledAppsScreen> {
  late final InstalledAppsController _controller = InstalledAppsController(
    widget.repository,
    initialSelection: widget.blockingController.config.blockedPackages,
  );

  @override
  void initState() {
    super.initState();
    _controller.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final saved = await widget.blockingController.saveBlockedPackages(
      _controller.selectedPackages,
    );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save: ${widget.blockingController.error}'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text('Select apps (${_controller.selectedPackages.length})'),
          actions: [
            TextButton(
              onPressed: _controller.isLoading ? null : _save,
              child: const Text('SAVE'),
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search apps (e.g. Roblox)',
                  border: OutlineInputBorder(),
                ),
                onChanged: _controller.search,
              ),
            ),
            Expanded(child: _buildList()),
          ],
        ),
      ),
    );
  }

  Widget _buildList() {
    if (_controller.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    final error = _controller.error;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Could not load installed apps:\n$error'),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _controller.load,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    final apps = _controller.visibleApps;
    if (apps.isEmpty) return const Center(child: Text('No apps found'));

    return ListView.builder(
      itemCount: apps.length,
      itemBuilder: (context, index) => _AppTile(
        app: apps[index],
        selected: _controller.isSelected(apps[index].packageName),
        onToggle: () => _controller.toggle(apps[index].packageName),
      ),
    );
  }
}

class _AppTile extends StatelessWidget {
  const _AppTile({
    required this.app,
    required this.selected,
    required this.onToggle,
  });

  final InstalledApp app;
  final bool selected;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      value: selected,
      onChanged: (_) => onToggle(),
      secondary: Image.memory(
        app.icon,
        width: 40,
        height: 40,
        gaplessPlayback: true,
      ),
      title: Text(app.label),
      subtitle: Text(
        app.isSystemApp ? '${app.packageName} · preinstalled' : app.packageName,
      ),
    );
  }
}
