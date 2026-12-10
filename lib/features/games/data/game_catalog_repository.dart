import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/game_catalog.dart';

/// Loads the game list bundled with the app (later possibly a downloaded,
/// newer copy with the bundled one as fallback).
class GameCatalogRepository {
  GameCatalogRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static const assetPath = 'assets/game_catalog.json';

  final AssetBundle _bundle;
  GameCatalog? _cached;

  /// Never fails: without the list, games are still found through Android's
  /// own game category, so an empty catalog is a safe fallback.
  Future<GameCatalog> load() async {
    final cached = _cached;
    if (cached != null) return cached;
    try {
      // cache: false because the parsed catalog is cached here already.
      final text = await _bundle.loadString(assetPath, cache: false);
      final json = jsonDecode(text);
      return _cached = GameCatalog.fromJson(json as Map<String, Object?>);
    } on Exception catch (e) {
      debugPrint('Game catalog could not be loaded: $e');
      return GameCatalog.empty;
    }
  }
}
