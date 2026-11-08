import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The design has one palette (lib/core/theme). Hard-coded hex colors and Material's named hues anywhere else fail this test: add a token instead.
/// The allowlist is pure artwork drawn by painters (flames, the Engine orb, rank badges), which has its own colors by design.
const _artwork = {
  'lib/features/cardio/presentation/engine_orb.dart',
  'lib/features/gamification/presentation/fire_streak.dart',
  'lib/features/ranks/presentation/rank_badge.dart',
};

void main() {
  test('no hard-coded colors outside the token files and the artwork painters', () {
    final hex = RegExp(r'Color\(\s*0x[0-9A-Fa-f]{6,8}\s*\)|Color\.from(ARGB|RGBO)\(|(?<![A-Za-z])Colors\.(blue|red|green|orange|amber|yellow|purple|teal|cyan|indigo|pink|lime|lightBlue|lightGreen|deepOrange|deepPurple|brown|grey|blueGrey)\b');
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      final path = f.path;
      if (!path.endsWith('.dart') || path.startsWith('lib/core/theme/') || _artwork.contains(path)) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        if (hex.hasMatch(lines[i])) offenders.add('$path:${i + 1}: ${lines[i].trim()}');
      }
    }
    expect(offenders, isEmpty, reason: 'Use tokens from lib/core/theme (AppColors, SpotterTokens):\n${offenders.join('\n')}');
  });

  test('the old blue (#5AB8FF) is gone everywhere', () {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      expect(f.readAsStringSync().toUpperCase().contains('5AB8FF'), isFalse, reason: f.path);
    }
  });
}
