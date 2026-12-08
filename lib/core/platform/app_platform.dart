import 'package:flutter/foundation.dart';

/// iOS and Android block apps differently (Screen Time API vs accessibility
/// service), so a few screens differ. Using defaultTargetPlatform keeps this
/// testable: tests can set debugDefaultTargetPlatformOverride.
bool get isIOS => defaultTargetPlatform == TargetPlatform.iOS;
