import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../data/permissions_repository.dart';
import '../domain/permission_status.dart';

/// App-wide permission state. Refresh it whenever the app resumes, because the
/// user changes these permissions in system Settings, outside our app.
class PermissionsController extends ChangeNotifier {
  PermissionsController(this._repository);

  final PermissionsRepository _repository;

  PermissionStatus _status = PermissionStatus.unknown;
  PermissionStatus get status => _status;

  String? _error;
  String? get error => _error;

  Future<void> refresh() => _run(() async {
    _status = await _repository.getStatus();
  });

  Future<void> requestScreenTimeAccess() => _run(() async {
    _status = await _repository.requestScreenTimeAccess();
  });

  Future<void> openAccessibilitySettings() =>
      _run(_repository.openAccessibilitySettings);

  Future<void> openAppDetailsSettings() =>
      _run(_repository.openAppDetailsSettings);

  Future<void> requestNotifications() => _run(_repository.requestNotifications);

  Future<void> openUsageAccessSettings() =>
      _run(_repository.openUsageAccessSettings);

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      _error = null;
    } on AppException catch (e) {
      _error = e.message;
    }
    notifyListeners();
  }
}
