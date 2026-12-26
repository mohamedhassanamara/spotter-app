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

  testWidgets('progress', (t) => tour(t, 'progress', {'body': ('/progress', 3), 'recovery': ('/progress?tab=body&mode=recovery', 1), 'lifts': ('/progress?tab=lifts', 1), 'history': ('/progress?tab=history', 2), 'ladder': ('/ladder', 2), 'cardio': ('/progress?tab=cardio', 2)}));
  testWidgets('you', (t) => tour(t, 'you', {'profile': ('/profile', 3), 'settings': ('/settings', 2), 'card': ('/my-card', 1), 'medals': ('/achievements', 2)}));
  testWidgets('prefs', (t) => tour(t, 'prefs', {for (final p in ['training', 'gym', 'heart', 'look', 'spotter', 'reminders', 'health', 'data', 'privacy', 'about']) p: ('/settings/page/$p', 1), 'feedback': ('/settings/feedback', 1)}));
  testWidgets('shop', (t) => tour(t, 'shop', {'store': ('/store', 3), 'themes': ('/store?shelf=themes', 3), 'cardshelf': ('/store?shelf=card', 2), 'extras': ('/store?shelf=extras', 2), 'look': ('/settings/page/look', 1), 'mycard': ('/my-card', 2), 'inventory': ('/inventory', 1), 'season': ('/season', 2), 'wallet': ('/store/wallet', 1), 'challenges': ('/challenges', 2)}));
  testWidgets('details', (t) => tour(t, 'details', {'exercise': ('/exercise/BENCH', 3), 'routine': ('/routine/1', 2), 'session': ('/session/8', 2), 'pick': ('/pick-exercise', 1), 'new': ('/exercise-new', 1), 'past': ('/log-past?date=2026-10-12', 1), 'import': ('/import', 1), 'errors': ('/settings/errors', 1)}));
}
