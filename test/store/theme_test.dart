import 'dart:convert';
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/theme/app_theme.dart';

/// Every theme the store sells, straight from assets/themes/.
List<ThemePack> packs() {
  final ids = (jsonDecode(File('assets/themes/index.json').readAsStringSync()) as List<dynamic>).cast<String>();
  return [for (final id in ids) ThemePack.parse(File('assets/themes/$id.json').readAsStringSync())];
}

void main() {
  final all = packs();

  test('the store has the 5 simple themes and at least 3 premium packs', () {
    expect(all.where((p) => p.tier == ThemeTier.simple).map((p) => p.id), containsAll(['mint_dark', 'ocean', 'ember', 'volt', 'clean_light']));
    expect(all.where((p) => p.tier == ThemeTier.premium), hasLength(greaterThanOrEqualTo(3)));
    expect(all.first.id, 'mint_dark', reason: 'the default comes first');
    expect(all.map((p) => p.id).toSet(), hasLength(all.length));
  });

  test('Mint Dark in its data file is the built-in default, token for token', () {
    final file = all.firstWhere((p) => p.id == 'mint_dark').colors.byName;
    final builtIn = ThemeColors.mintDark.byName;
    for (final k in builtIn.keys) {
      expect(file[k]!.toARGB32(), builtIn[k]!.toARGB32(), reason: k);
    }
  });

  test('every file sets every color token (no silent fallback to Mint Dark)', () {
    for (final id in [for (final p in all) p.id]) {
      final raw = (jsonDecode(File('assets/themes/$id.json').readAsStringSync()) as Map<String, dynamic>)['colors'] as Map<String, dynamic>;
      expect(raw.keys.toSet(), containsAll(ThemeColors.mintDark.byName.keys), reason: id);
    }
  });

  for (final p in all) {
    group(p.name, () {
      final c = p.colors;
      final grounds = {'background': c.background, 'surface': c.surface, 'surfaceHigh': c.surfaceHigh};

      test('text contrast is at least 4.5:1 on every surface', () {
        for (final g in grounds.entries) {
          for (final t in {'textPrimary': c.textPrimary, 'textSecondary': c.textSecondary}.entries) {
            expect(contrastRatio(t.value, g.value), greaterThanOrEqualTo(4.5), reason: '${t.key} on ${g.key}');
          }
        }
      });

      test('accent text (primary, warning, danger, streak, XP, green, hold) reads at 4.5:1', () {
        final accents = {'primary': c.primary, 'warning': c.warning, 'danger': c.danger, 'streak': c.streak, 'xp': c.xp, 'green': c.green, 'hold': c.hold};
        for (final g in grounds.entries) {
          for (final a in accents.entries) {
            expect(contrastRatio(a.value, g.value), greaterThanOrEqualTo(4.5), reason: '${a.key} on ${g.key}');
          }
        }
        expect(contrastRatio(c.onPrimary, c.primary), greaterThanOrEqualTo(4.5), reason: 'button label on primary');
      });

      test('tier colors stay recognizable: the same hue, readable as text', () {
        for (final (i, tier) in tierColors.indexed) {
          final ink = readableOn(tier, c.surface);
          expect(contrastRatio(ink, c.surface), greaterThanOrEqualTo(4.5), reason: 'tier $i');
          final a = HSLColor.fromColor(tier), b = HSLColor.fromColor(ink);
          if (a.saturation > 0.15) {
            final d = (a.hue - b.hue).abs();
            expect(d > 180 ? 360 - d : d, lessThan(12), reason: 'tier $i keeps its hue');
          }
        }
      });

      test('a premium pack sets its own look; a simple theme keeps the shared layout styles', () {
        if (p.tier == ThemeTier.premium) {
          expect(p.spotterOutfit, isNotNull);
          final styles = {p.card.surface, p.nav.look, p.hero, p.bar, p.celebration.effect};
          expect(styles, hasLength(5));
        } else {
          expect(p.spotterOutfit, isNull);
          expect(p.nav.look, ThemePack.mintDark.nav.look);
          expect(p.hero, ThemePack.mintDark.hero);
        }
      });
    });
  }
}
