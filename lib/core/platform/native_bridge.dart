import 'package:flutter/services.dart';

import '../errors/app_exception.dart';

/// The only place that talks to the Android method channel.
///
/// Repositories use this, so widgets never touch platform code, and every native
/// failure turns into an [AppException] instead of being swallowed.
class NativeBridge {
  NativeBridge({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'app_blocker/native';

  final MethodChannel _channel;

  Future<Map<String, Object?>> invokeMap(
    String method, [
    Map<String, Object?>? arguments,
  ]) async {
    final result = await _guard(
      () => _channel.invokeMapMethod<String, Object?>(method, arguments),
    );
    if (result == null) {
      throw AppException('Native method "$method" returned no data.');
    }
    return result;
  }

  Future<List<Object?>> invokeList(String method) async {
    final result = await _guard(
      () => _channel.invokeListMethod<Object?>(method),
    );
    if (result == null) {
      throw AppException('Native method "$method" returned no data.');
    }
    return result;
  }

  Future<void> invokeVoid(String method, [Map<String, Object?>? arguments]) =>
      _guard(() => _channel.invokeMethod<void>(method, arguments));

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on PlatformException catch (e) {
      // Native messages are written for users; the code is only a fallback.
      throw AppException(e.message ?? 'Native error (${e.code}).');
    } on MissingPluginException {
      throw const AppException(
        'The native app blocker is not available. This prototype only runs on Android.',
      );
    }
  }
}
