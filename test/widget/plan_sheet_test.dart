import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/app_driver.dart';

/// The ready-made plans can be looked at and left without taking one.
void main() {
  for (final (phone, text) in const [('17pro', 1.0), ('se', 1.6)]) {
    testWidgets('Plans closes with its button and by pulling it down ($phone, text $text)', (t) async {
      final d = await AppDriver.open(t, 'plans-$phone', phone: phone, text: text);
      await d.go('/train');
      final before = (await t.runAsync(() => d.db.select(d.db.routines).get()))!.length;
      const open = ValueKey('train-plans');
      final close = find.byKey(const ValueKey('sheet-close'));

      await d.tap(open);
      await d.shot('sheet');
      // Still there after reading to the end.
      await t.drag(find.byType(SingleChildScrollView).hitTestable().last, const Offset(0, -900));
      await d.settle(8);
      expect(close.hitTestable(), findsOneWidget);
      await d.tap(close);
      expect(find.text('Ready-made plans'), findsNothing);

      await d.tap(open);
      await t.fling(find.text('Ready-made plans'), const Offset(0, 500), 1500);
      await d.settle();
      expect(find.text('Ready-made plans'), findsNothing);
      expect((await t.runAsync(() => d.db.select(d.db.routines).get()))!.length, before);
      await d.close();
    });
  }
}
