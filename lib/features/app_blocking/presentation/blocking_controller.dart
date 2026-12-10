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

  /// Background refresh (also on app resume). Keeps any error on screen.
  Future<void> load() => _run(_repository.getConfig, clearError: false);

  Future<bool> setProtectionEnabled(bool enabled) =>
      _run(() => _repository.setProtectionEnabled(enabled));

  /// iOS only: choose apps in Apple's picker.
  Future<bool> pickApps() => _run(_repository.pickApps);

  Future<bool> enableStrictMode(String pin, {String? ownerEmail}) =>
      _run(() => _repository.enableStrictMode(pin, ownerEmail: ownerEmail));

  Future<bool> disableStrictMode(String pin) =>
      _run(() => _repository.disableStrictMode(pin));

  /// The parent PIN for another protected action; Strict mode stays on.
  /// Returns null when it's right, otherwise why not (wrong, locked out).
  /// Doesn't touch [error]: that one is shown on Home and other screens.
  Future<String?> verifyParentPin(String pin) async {
    try {
      _config = await _repository.verifyParentPin(pin);
      return null;
    } on AppException catch (e) {
      return e.message;
    }
  }

  /// Leaving the screen that showed [error] (e.g. a wrong PIN on Parent PIN),
  /// so it doesn't follow the parent to Home.
  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  /// A forgotten PIN: only after the account password was confirmed.
  Future<bool> resetParentPin(String pin) =>
      _run(() => _repository.resetParentPin(pin));

  Future<bool> setOnboardingCompleted(bool completed) =>
      _run(() => _repository.setOnboardingCompleted(completed));

  Future<bool> allowGameSuggestion(String packageName) =>
      _run(() => _repository.allowGameSuggestion(packageName));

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
