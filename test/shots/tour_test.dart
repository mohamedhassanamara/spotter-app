import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/program/data/starter_plan_installer.dart';
import 'package:spotter/features/program/domain/starter_plans.dart';

import 'app_driver.dart';

/// Every screen that can be opened by its address, scrolled twice. Split over tests so the files' parts stay short.
void main() {
  Future<void> tour(WidgetTester tester, String name, Map<String, (String, int)> screens) async {
    final d = await AppDriver.open(tester, name, history: someHistory, seed: (db, now) => StarterPlanInstaller(db).install(StarterPlan.upperLower, now: now));
    for (final MapEntry(key: what, value: (route, pages)) in screens.entries) {
      if (route.contains('BENCH')) {
        final row = await tester.runAsync(() => (d.db.select(d.db.exercises)..where((e) => e.name.equals('Barbell Bench Press'))).getSingle());
        d.router.push('/exercise/${Uri.encodeComponent(row!.id)}');
        await d.settle(16);
      }
      final tab = const {'/home', '/train', '/progress', '/profile', '/cardio'}.any(route.startsWith);
      if (!route.contains('BENCH')) tab ? await d.go(route, 16) : await d.push(route, 16);
      await d.shot(what);
      for (var i = 1; i < pages; i++) {
        await tester.drag(find.byType(Scrollable).hitTestable().last, const Offset(0, -640), warnIfMissed: false);
        await d.settle(6);
        await d.shot('$what$i');
      }
      if (!tab) {
        d.router.pop();
        await d.settle(8);
      }
    }
    await d.close();
  }

  testWidgets('tabs', (t) => tour(t, 'tabs', {'home': ('/home', 2), 'train': ('/train', 2), 'progress': ('/progress', 2), 'profile': ('/profile', 2)}));
  testWidgets('pages', (t) => tour(t, 'pages', {'ladder': ('/ladder', 1), 'settings': ('/settings', 2), 'exercise': ('/exercise/BENCH', 1)}));
}
