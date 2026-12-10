import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../games/data/game_catalog_repository.dart';
import '../../games/domain/game_catalog.dart';
import '../data/installed_apps_repository.dart';
import '../domain/installed_app.dart';

enum AppFilter { all, games, others }

/// State of "Find games": installed apps grouped into known games, other
/// games and other apps, and the apps the parent picks to block. Apps that
/// are already blocked are shown but stay blocked (unblocking is on the
/// Games tab).
class InstalledAppsController extends ChangeNotifier {
  InstalledAppsController(
    this._repository,
    this._catalogRepository, {
    required Set<String> blockedPackages,
  }) : _blocked = {...blockedPackages};

  /// Other apps shown before "Show all".
  static const collapsedOtherApps = 5;

  final InstalledAppsRepository _repository;
  final GameCatalogRepository _catalogRepository;
  final Set<String> _blocked;
  final Set<String> _toAdd = {};

  List<InstalledApp> _apps = const [];
  GameCatalog _catalog = GameCatalog.empty;
  String _query = '';
  AppFilter _filter = AppFilter.all;
  bool _showAllOthers = false;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  AppFilter get filter => _filter;
  bool get isSearching => _query.isNotEmpty;
  int get checkedAppCount => _apps.length;

  GameSource? sourceOf(InstalledApp app) =>
      _catalog.sourceOf(app.packageName, declaresGame: app.declaresGame);

  /// Our list's name for a known game, when it differs from the app's label.
  String? catalogNameFor(InstalledApp app) {
    final name = _catalog.entryForPackage(app.packageName)?.name;
    return name == null || name == app.label ? null : name;
  }

  bool isBlocked(String packageName) => _blocked.contains(packageName);
  bool isSelected(String packageName) => _toAdd.contains(packageName);

  List<InstalledApp> get knownGames => _section(GameSource.catalog);
  List<InstalledApp> get otherGames => _section(GameSource.category);

  /// Not identified as games. Collapsed to a few unless expanded, searched
  /// or filtered to "Other apps".
  List<InstalledApp> get otherApps {
    final apps = _allOtherApps;
    final expanded =
        _showAllOthers || isSearching || _filter == AppFilter.others;
    return expanded ? apps : apps.take(collapsedOtherApps).toList();
  }

  /// How many other apps are hidden behind "Show all".
  int get hiddenOtherAppCount => _allOtherApps.length - otherApps.length;

  /// Size of a section and how many in it are blocked, counting apps hidden
  /// behind "Show all" too. [source] null = other apps.
  ({int total, int blocked}) sectionStats(GameSource? source) {
    final apps = source == null ? _allOtherApps : _section(source);
    return (
      total: apps.length,
      blocked: apps.where((app) => isBlocked(app.packageName)).length,
    );
  }

  List<InstalledApp> get allGames =>
      _apps.where((app) => sourceOf(app) != null).toList();

  int get otherAppCount => _apps.length - allGames.length;

  bool get allGamesSelected => allGames.every(
    (app) => isBlocked(app.packageName) || isSelected(app.packageName),
  );

  int get selectedCount => _toAdd.length;

  /// Whether the parent also picked apps that aren't games ("Block 3 apps").
  bool get selectionIncludesOtherApps =>
      _apps.any((app) => isSelected(app.packageName) && sourceOf(app) == null);

  /// What to save: the blocked apps plus the new picks.
  Set<String> get packagesToBlock => {..._blocked, ..._toAdd};

  Future<void> load() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      // The bundled catalog loads instantly and never fails (empty fallback).
      _catalog = await _catalogRepository.load();
      _apps = await _repository.getLaunchableApps(refresh: true);
    } on AppException catch (e) {
      _error = e.message;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void toggle(String packageName) {
    if (isBlocked(packageName)) return;
    if (!_toAdd.remove(packageName)) _toAdd.add(packageName);
    notifyListeners();
  }

  /// Picks every game not blocked yet. Nothing is blocked until saved.
  void selectAllGames() {
    _toAdd.addAll([
      for (final app in allGames)
        if (!isBlocked(app.packageName)) app.packageName,
    ]);
    notifyListeners();
  }

  void setFilter(AppFilter filter) {
    _filter = filter;
    notifyListeners();
  }

  void showAllOtherApps() {
    _showAllOthers = true;
    notifyListeners();
  }

  void search(String query) {
    _query = query.trim();
    notifyListeners();
  }

  /// Other apps matching the search and filter, ignoring "Show all".
  List<InstalledApp> get _allOtherApps {
    if (_filter == AppFilter.games) return const [];
    return _visible.where((app) => sourceOf(app) == null).toList();
  }

  List<InstalledApp> _section(GameSource source) {
    if (_filter == AppFilter.others) return const [];
    return _visible.where((app) => sourceOf(app) == source).toList();
  }

  List<InstalledApp> get _visible {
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
}
