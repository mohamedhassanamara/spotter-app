import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/program/data/starter_plan_installer.dart';
import 'package:spotter/features/program/domain/starter_plans.dart';

import 'app_driver.dart';

void main() {
  testWidgets('a workout, from start to rest to the end', (tester) async {
    final d = await AppDriver.open(tester, 'workout', history: someHistory, seed: (db, now) => StarterPlanInstaller(db).install(StarterPlan.upperLower, now: now));
    await d.tap(const ValueKey('home-primary-action'), 24);
    await d.shot('start');
    await d.tap(const ValueKey('dock-log'));
    await d.shot('rest');
    await d.tap(const ValueKey('rest-skip'));
    await d.tap(const ValueKey('dock-kg'));
    await d.shot('keypad');
    await d.tap(const ValueKey('key-hide'));
    final done = await tester.runAsync(() => (d.db.select(d.db.workoutSets)..where((s) => s.completed.equals(true))).get());
    expect(done!.where((s) => s.completedAt == d.now), hasLength(1));
    // The rest of the workout, set by set, from the dock alone.
    for (var i = 0; i < 40 && find.byKey(const ValueKey('dock-log')).evaluate().isNotEmpty; i++) {
      await d.tap(const ValueKey('dock-log'), 6);
      if (find.byKey(const ValueKey('rest-skip')).evaluate().isNotEmpty) await d.tap(const ValueKey('rest-skip'), 5);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 380)));
    }
    await d.shot('all-done');
    await d.tap(const ValueKey('dock-finish'), 6);
    await d.shot('summary-heating');
    await d.settle(20);
    await d.shot('summary');
    await d.scroll(500);
    await d.shot('summary-more');
    await d.tap(const ValueKey('after-continue'), 70);
    await d.shot('ranks');
    await d.tap(const ValueKey('after-continue'), 40);
    await d.shot('streak');
    await d.close();
  });

  testWidgets('on the smallest phone', (tester) async {
    final d = await AppDriver.open(tester, 'workout-se', phone: 'se', text: 1.3, history: someHistory, seed: (db, now) => StarterPlanInstaller(db).install(StarterPlan.upperLower, now: now));
    await d.tap(const ValueKey('home-primary-action'), 24);
    await d.shot('start');
    await d.tap(const ValueKey('dock-log'));
    await d.shot('rest');
    await d.close();
  });
}
