import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/demo_data.dart';
import 'app_driver.dart';

/// Progress on two phones with the demo data: every tab top to bottom, a link into an open Progress, a region and a muscle on the rank
/// chart, and choosing which lifts count. Pictures only with LOOK=<folder>.
void main() {
  for (final (phone, text) in const [('17pro', 1.0), ('se', 1.3)]) {
    Future<AppDriver> open(WidgetTester t, String name) =>
        AppDriver.open(t, '$name-$phone', phone: phone, text: text, at: DateTime(2026, 12, 9, 17, 41), seed: (db, now) => fillDemo(db, at: now, strength: 1.45));

    testWidgets('Progress tabs on $phone at text $text', (t) async {
      final d = await open(t, 'p');
      for (final (tab, pages) in const [('ranks', 5), ('body', 2), ('lifts', 2), ('history', 2)]) {
        await d.go('/progress', 12);
        await d.tap(find.widgetWithText(Tab, '${tab[0].toUpperCase()}${tab.substring(1)}'), 40);
        await d.shot(tab);
        for (var i = 2; i <= pages; i++) {
          await t.drag(find.byType(Scrollable).hitTestable().last, const Offset(0, -560), warnIfMissed: false);
          await d.settle(10);
          await d.shot('$tab-$i');
        }
        d.router.go('/home');
        await d.settle(6);
      }
      await d.close();
    });

    testWidgets('Progress links, chart and choice on $phone at text $text', (t) async {
      final d = await open(t, 'q');
      await d.go('/progress?tab=body&mode=volume', 30);
      await d.shot('volume');
      await t.drag(find.byType(Scrollable).hitTestable().last, const Offset(0, -560), warnIfMissed: false);
      await d.settle(10);
      await d.shot('volume-2');
      await d.go('/progress?tab=ranks', 30); // Progress is open: the link still goes to its tab
      await d.tap(const ValueKey('evolution-region-legs'), 30);
      await d.tap(const ValueKey('evolution-range'));
      await d.shot('range');
      await d.tap(const ValueKey('evolution-range-all'), 30);
      await d.shot('legs');
      await d.tap(const ValueKey('evolution-muscle-quadriceps'), 30);
      await d.shot('quads');
      final plot = find.byKey(const ValueKey('evolution-plot'));
      await t.ensureVisible(plot);
      await d.settle(4);
      await t.tap(plot);
      await d.settle(6);
      expect(find.byKey(const ValueKey('evolution-tooltip')), findsOneWidget);
      await d.shot('reading');
      final choose = find.byKey(const ValueKey('choose-lifts'));
      for (var i = 0; i < 12 && choose.hitTestable().evaluate().isEmpty; i++) {
        await t.dragFrom(t.getCenter(find.byType(TabBarView)), const Offset(0, -300));
        await d.settle(4);
      }
      await d.tap(const ValueKey('choose-lifts'), 20);
      await d.shot('choosing');
      await d.close();
    });
  }
}
