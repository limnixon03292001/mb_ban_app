import 'dart:convert';
import 'dart:io';

import 'package:app_1_ban_app/features/games/data/game_catalog_repository.dart';
import 'package:app_1_ban_app/features/games/domain/game_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

/// Checks the bundled game list itself, so a bad edit fails the tests.
void main() {
  late GameCatalog catalog;

  setUpAll(() {
    final json = File(GameCatalogRepository.assetPath).readAsStringSync();
    catalog = GameCatalog.fromJson(jsonDecode(json) as Map<String, Object?>);
  });

  test('contains the games parents ask about most', () {
    expect(catalog.entryForPackage('com.roblox.client')?.name, 'Roblox');
    expect(
      catalog.entryForPackage('com.mojang.minecraftpe')?.name,
      'Minecraft',
    );
    expect(
      catalog.entryForPackage('com.supercell.brawlstars')?.name,
      'Brawl Stars',
    );
    expect(catalog.entryForPackage('com.android.chrome'), isNull);
  });

  test('ids and package names are unique and well-formed', () {
    final ids = catalog.entries.map((entry) => entry.id).toList();
    expect(ids.toSet().length, ids.length, reason: 'duplicate id');

    final packages = [
      for (final entry in catalog.entries) ...entry.androidPackages,
    ];
    expect(
      packages.toSet().length,
      packages.length,
      reason: 'duplicate package',
    );

    // Android package names: at least two dot-separated segments, each
    // starting with a letter.
    final validPackage = RegExp(r'^[A-Za-z][\w]*(\.[A-Za-z][\w]*)+$');
    for (final entry in catalog.entries) {
      expect(entry.name, isNotEmpty);
      expect(entry.androidPackages, isNotEmpty, reason: entry.id);
      for (final package in entry.androidPackages) {
        expect(validPackage.hasMatch(package), isTrue, reason: package);
      }
    }
  });

  test('a game with several editions matches each of them', () {
    expect(catalog.entryForPackage('com.dts.freefireth')?.id, 'free_fire');
    expect(catalog.entryForPackage('com.dts.freefiremax')?.id, 'free_fire');
  });
}
