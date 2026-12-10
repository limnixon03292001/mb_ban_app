/// A game from our curated list of games popular with children.
class GameCatalogEntry {
  const GameCatalogEntry({
    required this.id,
    required this.name,
    required this.androidPackages,
  });

  final String id;
  final String name;

  /// Google Play package names (some games have several, e.g. a "Lite" edition).
  final List<String> androidPackages;

  factory GameCatalogEntry.fromJson(Map<String, Object?> json) =>
      GameCatalogEntry(
        id: json['id'] as String,
        name: json['name'] as String,
        androidPackages: [
          ...((json['android'] as List<Object?>?) ?? const []).cast<String>(),
        ],
      );
}

/// How an installed app was recognized as a game (shown as a badge).
enum GameSource {
  /// In our curated list: "Known game".
  catalog,

  /// The developer declared it a game (Android app category): "Game category".
  category,
}

/// The curated game list, looked up by package name on the device. The list of
/// installed apps is never sent anywhere.
class GameCatalog {
  GameCatalog(this.entries)
    : _byPackage = {
        for (final entry in entries)
          for (final package in entry.androidPackages) package: entry,
      };

  static final empty = GameCatalog(const []);

  final List<GameCatalogEntry> entries;
  final Map<String, GameCatalogEntry> _byPackage;

  /// The catalog game an installed Android app belongs to, if any.
  GameCatalogEntry? entryForPackage(String packageName) =>
      _byPackage[packageName];

  /// Whether an installed app is a game, and how we know; null if it isn't
  /// known to be one. The catalog wins over the app's own declaration.
  GameSource? sourceOf(String packageName, {required bool declaresGame}) {
    if (_byPackage.containsKey(packageName)) return GameSource.catalog;
    return declaresGame ? GameSource.category : null;
  }

  factory GameCatalog.fromJson(Map<String, Object?> json) => GameCatalog([
    for (final game in (json['games'] as List<Object?>? ?? const []))
      GameCatalogEntry.fromJson(game! as Map<String, Object?>),
  ]);
}
