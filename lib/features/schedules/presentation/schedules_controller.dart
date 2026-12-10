import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../data/schedules_repository.dart';
import '../domain/app_rule.dart';
import '../domain/managed_app.dart';

/// The blocked apps with their rules and today's usage (Android): the Games
/// tab, the Home screen's "Blocked right now" list and the rule editor.
class SchedulesController extends ChangeNotifier {
  SchedulesController(this._repository);

  final SchedulesRepository _repository;

  SchedulesOverview? _overview;
  SchedulesOverview? get overview => _overview;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  /// Also used to refresh usage when the user comes back from Settings.
  Future<void> load() async {
    _isLoading = _overview == null;
    notifyListeners();
    try {
      _overview = await _repository.getOverview();
      _error = null;
    } on AppException catch (e) {
      _error = e.message;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Returns true when saved, so the editor closes only on success.
  Future<bool> saveRule(String packageName, AppRule rule) async {
    try {
      await _repository.setRule(packageName, rule);
    } on AppException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    }
    final overview = _overview;
    if (overview != null) {
      _overview = SchedulesOverview(
        usageAccessGranted: overview.usageAccessGranted,
        apps: [
          for (final app in overview.apps)
            app.packageName == packageName ? app.withRule(rule) : app,
        ],
      );
    }
    _error = null;
    notifyListeners();
    return true;
  }
}
