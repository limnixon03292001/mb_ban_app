import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../data/blocking_repository.dart';
import '../domain/blocking_config.dart';

/// App-wide state of the blocking configuration.
class BlockingController extends ChangeNotifier {
  BlockingController(this._repository);

  final BlockingRepository _repository;

  BlockingConfig _config = BlockingConfig.empty;
  BlockingConfig get config => _config;

  bool _isBusy = false;
  bool get isBusy => _isBusy;

  String? _error;
  String? get error => _error;

  /// Background refresh (also on app resume). Keeps any error on screen: e.g. a
  /// cancelled screen-lock prompt reports its error just before the app resumes.
  Future<void> load() => _run(_repository.getConfig, clearError: false);

  Future<void> setProtectionEnabled(bool enabled) =>
      _run(() => _repository.setProtectionEnabled(enabled));

  /// iOS only: choose apps in Apple's picker.
  Future<bool> pickApps() => _run(_repository.pickApps);

  Future<bool> enableStrictMode(String pin) =>
      _run(() => _repository.enableStrictMode(pin));

  Future<bool> disableStrictMode(String pin) =>
      _run(() => _repository.disableStrictMode(pin));

  Future<bool> requestPinRecovery() => _run(_repository.requestPinRecovery);

  Future<bool> cancelPinRecovery() => _run(_repository.cancelPinRecovery);

  Future<bool> completePinRecovery() => _run(_repository.completePinRecovery);

  Future<void> openScreenLockSettings() async {
    try {
      await _repository.openScreenLockSettings();
    } on AppException catch (e) {
      _error = e.message;
      notifyListeners();
    }
  }

  /// Returns true when saved, so screens can close only on success.
  Future<bool> saveBlockedPackages(Set<String> packages) =>
      _run(() => _repository.setBlockedPackages(packages));

  Future<bool> _run(
    Future<BlockingConfig> Function() action, {
    bool clearError = true,
  }) async {
    _isBusy = true;
    if (clearError) _error = null;
    notifyListeners();
    try {
      _config = await action();
      return true;
    } on AppException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }
}
