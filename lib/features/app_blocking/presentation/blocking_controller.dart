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

  Future<void> load() => _run(_repository.getConfig);

  Future<void> setProtectionEnabled(bool enabled) =>
      _run(() => _repository.setProtectionEnabled(enabled));

  /// Returns true when saved, so screens can close only on success.
  Future<bool> saveBlockedPackages(Set<String> packages) =>
      _run(() => _repository.setBlockedPackages(packages));

  Future<bool> _run(Future<BlockingConfig> Function() action) async {
    _isBusy = true;
    _error = null;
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
