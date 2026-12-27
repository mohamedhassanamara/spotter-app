import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'theme_pack.dart';

/// Every theme the app ships, read once from assets/themes/ (index.json lists the files in store order).
abstract final class ThemeRegistry {
  static const indexAsset = 'assets/themes/index.json';
  static List<ThemePack> _all = const [ThemePack.mintDark];
  static bool _loaded = false;

  static List<ThemePack> get all => _all;
  static bool get loaded => _loaded;

  static ThemePack byId(String? id) => _all.firstWhere((t) => t.id == id, orElse: () => _all.first);

  static Future<void> load([AssetBundle? bundle]) async {
    if (_loaded) return;
    final b = bundle ?? rootBundle;
    final ids = (jsonDecode(await b.loadString(indexAsset)) as List<dynamic>).cast<String>();
    _all = [for (final id in ids) ThemePack.parse(await b.loadString('assets/themes/$id.json'))];
    _loaded = true;
  }

  /// Tests: set the list directly.
  static void debugSet(List<ThemePack> packs) {
    _all = packs;
    _loaded = true;
  }
}
