import 'package:drift/drift.dart' show TableUpdate;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/core/ui/ui.dart';
import 'package:spotter/features/ranks/data/rank_exclusions.dart';

import '../support/demo_data.dart';
import 'app_driver.dart';

/// Progress must not reload under someone's eyes: the app saves settings by itself (the watch, Apple Health, the streak), which used to work
/// the ranks out again and put the rank chart back to its grey loading box.
void main() {
  testWidgets('Progress → Ranks stays as it is while the app saves something in the background', (t) async {
    final d = await AppDriver.open(t, 'still', seed: (db, now) => fillDemo(db, at: now));
    await d.go('/progress?tab=ranks', 40);
    final chart = find.byKey(const ValueKey('evolution-now'));
    expect(chart, findsOneWidget);
    final container = ProviderScope.containerOf(t.element(chart));
    final before = container.read(ranksProvider).value;
    var gone = 0;
    for (var i = 0; i < 5; i++) {
      await d.db.putSetting('something_else', '$i');
      for (var f = 0; f < 12; f++) {
        await d.settle(1);
        if (chart.evaluate().isEmpty || find.byType(SkeletonBox).evaluate().isNotEmpty) gone++;
      }
    }
    expect(gone, 0, reason: 'the chart went back to loading');
    expect(identical(container.read(ranksProvider).value, before), isTrue, reason: 'nothing about the ranks changed: not worked out again');
    // The history is read again (a workout synced from the watch): it takes a while, and the chart stays meanwhile.
    void look(Duration _) {
      if (find.byType(SkeletonBox).evaluate().isNotEmpty) gone++;
    }

    t.binding.addPersistentFrameCallback(look);
    for (var i = 0; i < 4; i++) {
      d.db.notifyUpdates({TableUpdate.onTable(d.db.sessions)});
      for (var f = 0; f < 20; f++) {
        await t.pump(const Duration(milliseconds: 4));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1)));
      }
    }
    expect(gone, 0, reason: 'the chart went back to loading while the history was read');
    // A real change still comes through, without the loading box.
    final lift = before!.exercises.first.exerciseId;
    await RankExclusions(d.db).set(lift, excluded: true);
    for (var f = 0; f < 30; f++) {
      await d.settle(1);
      expect(find.byType(SkeletonBox), findsNothing);
    }
    expect(container.read(ranksProvider).value!.exercises.any((e) => e.exerciseId == lift), isFalse);
    await d.close();
  });

  // The Week, Month, 3 Months and Year ranges were measured from this very second: every rebuild moved the line a little, and the chart
  // played its change again (its dates faded in anew, the point being read was let go).
  for (final range in ['week', 'month', 'threeMonths', 'year', 'all']) {
    testWidgets('the $range range stays as it is while time passes and the history is read again', (t) async {
      final start = DateTime(2026, 10, 14, 17, 40);
      // The day after: the rank moved a week before it, so the Week range begins on a slope.
      var now = start.add(const Duration(days: 1));
      final d = await AppDriver.open(t, 'still-$range', at: start, clock: () => now, seed: (db, at) => fillDemo(db, at: at));
      await d.go('/progress?tab=ranks', 40);
      await t.ensureVisible(find.byKey(ValueKey('evolution-range-$range')));
      await d.settle(4);
      await t.tap(find.byKey(ValueKey('evolution-range-$range')));
      await d.settle(20);
      final plot = find.byKey(const ValueKey('evolution-plot')), tip = find.byKey(const ValueKey('evolution-tooltip'));
      await t.ensureVisible(plot);
      await d.settle(4);
      await t.tap(plot);
      await d.settle(6);
      expect(tip, findsOneWidget);
      final container = ProviderScope.containerOf(t.element(plot));
      final before = container.read(rankEvolutionProvider).value;
      var faded = 0;
      for (var i = 0; i < 4; i++) {
        now = now.add(const Duration(minutes: 37));
        d.db.notifyUpdates({TableUpdate.onTable(d.db.sessions)});
        for (var f = 0; f < 40; f++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 4)));
          await t.pump(const Duration(milliseconds: 16));
          if (t.widgetList<Opacity>(find.descendant(of: plot, matching: find.byType(Opacity))).any((o) => o.opacity < 1)) faded++;
        }
      }
      expect(identical(container.read(rankEvolutionProvider).value, before), isFalse, reason: 'the history was read again');
      expect(faded, 0, reason: 'the chart played its change again');
      expect(tip, findsOneWidget, reason: 'the point being read stays');
      await d.close();
    });
  }
}
