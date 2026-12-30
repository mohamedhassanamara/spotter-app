import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/features/ranks/domain/ranks.dart';
import 'package:spotter/features/ranks/presentation/rank_sequence_screen.dart';
import 'package:spotter/features/ranks/presentation/rank_up_screen.dart';
import 'package:spotter/features/workout/data/finish_service.dart';

import '../golden/golden_helpers.dart';

/// The names of the lifts that went up are never cut, on the smallest phone and with large text.
void main() {
  setUpAll(loadGoldenFonts); // the letters of the default test font are squares
  const names = ['Overhead cable triceps extension', 'Chest-supported dumbbell row', 'Smith machine shoulder press'];
  RankChange lift(String n) => RankChange(name: n, fromScore: RankScore.of(Tier.gold, division: 1, rr: 90), toScore: RankScore.of(Tier.gold, division: 2, rr: 5), scope: RankChangeScope.exercise);

  for (final (size, scale) in [(const Size(390, 844), 1.0), (const Size(375, 667), 1.3), (const Size(320, 568), 1.0)]) {
    for (final (what, screen) in [
      ('rank up', RankUpScreen(changes: [demoRankUps().first, for (final n in names) lift(n)], onDone: () {})),
      ('rank up with one more', RankUpScreen(changes: [demoRankUps().first, lift(names.first)], onDone: () {})),
      ('rank progress', RankSequenceScreen(gains: [for (final n in names) lift(n)], onDone: () {})),
    ]) {
      testWidgets('$what at $size × $scale', (tester) async {
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await tester.pumpWidget(MaterialApp(theme: buildAppTheme(), home: screen));
        await tester.pump(const Duration(seconds: 4));
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        for (final n in names) {
          if (find.text(n).evaluate().isEmpty) {
            expect(what, 'rank up with one more');
            continue;
          }
          final p = tester.renderObject<RenderParagraph>(find.descendant(of: find.text(n), matching: find.byType(RichText)));
          expect(p.didExceedMaxLines, isFalse, reason: n);
          expect(p.overflow, TextOverflow.clip, reason: 'no dots');
          expect(p.getMinIntrinsicWidth(double.infinity), lessThanOrEqualTo(p.constraints.maxWidth + 0.01), reason: '$n: no word is broken');
        }
      });
    }
  }
}
