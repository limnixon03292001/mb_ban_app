import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../data/installed_apps_repository.dart';
import '../domain/installed_app.dart';

/// State of the app picker: loaded apps, search filter and the unsaved selection.
class InstalledAppsController extends ChangeNotifier {
  InstalledAppsController(
    this._repository, {
    required Set<String> initialSelection,
  }) : _selected = {...initialSelection};

  final InstalledAppsRepository _repository;

  List<InstalledApp> _apps = const [];
  final Set<String> _selected;
  String _query = '';

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  Set<String> get selectedPackages => Set.unmodifiable(_selected);

  List<InstalledApp> get visibleApps {
    if (_query.isEmpty) return _apps;
    final query = _query.toLowerCase();
    return _apps
        .where(
          (app) =>
              app.label.toLowerCase().contains(query) ||
              app.packageName.toLowerCase().contains(query),
        )
        .toList();
  }

  bool isSelected(String packageName) => _selected.contains(packageName);

  Future<void> load() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _apps = await _repository.getLaunchableApps();
    } on AppException catch (e) {
      _error = e.message;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void toggle(String packageName) {
    if (!_selected.remove(packageName)) _selected.add(packageName);
    notifyListeners();
  }

  void search(String query) {
    _query = query.trim();
    notifyListeners();
  }
}
