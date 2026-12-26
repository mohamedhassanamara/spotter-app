import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/domain/units.dart';
import 'package:spotter/core/domain/weight_step.dart';
import 'package:spotter/features/program/data/starter_plan_installer.dart';
import 'package:spotter/features/program/domain/starter_plans.dart';

import '../golden/golden_helpers.dart';
import 'app_driver.dart';

/// The first two minutes, through the real app: a stranger gets from the icon to a running workout with their own numbers.
void main() {
  setUpAll(loadGoldenFonts);
  tearDown(() => Units.weight = WeightUnit.kg);

  testWidgets('first launch to the first workout', (tester) async {
    final d = await AppDriver.open(tester, 'first', onboarded: false);
    await d.shot('meet');
    await d.tap(const ValueKey('onboarding-start'));
    await d.shot('weight');
    await tester.drag(find.byKey(const ValueKey('weight-ruler')), const Offset(-110, 0));
    await d.settle(8);
    await d.shot('weight-moved');
    await d.tap(const ValueKey('onboarding-next'));
    await d.shot('plan');
    await d.tap(const ValueKey('days-4'));
    await d.shot('plan-4');
    await d.tap(const ValueKey('onboarding-next'));
    await d.shot('access');
    await d.tap(find.text('Allow').last);
    await d.tap(const ValueKey('onboarding-next'));
    await d.shot('ready');
    expect(await tester.runAsync(() => d.db.select(d.db.routines).get()), isEmpty, reason: 'nothing is written before the end');
    await d.tap(const ValueKey('onboarding-train'), 40);
    await d.shot('workout');
    final (weights, routines, sessions) = (await tester.runAsync(() async => (await d.db.select(d.db.bodyWeights).get(), await d.db.select(d.db.routines).get(), await d.db.select(d.db.sessions).get())))!;
    expect(weights.single.kg, 79);
    expect(routines.map((r) => r.name), StarterPlan.upperLower.days.map((x) => x.name));
    expect(sessions.single.name, 'Upper A');
    await d.close();
  });

  testWidgets('in pounds, looking around first; the plan is there', (tester) async {
    final d = await AppDriver.open(tester, 'pounds', onboarded: false);
    await d.tap(const ValueKey('onboarding-start'));
    await d.tap(const ValueKey('unit-lb'));
    await d.shot('weight-lb');
    await d.tap(const ValueKey('onboarding-skip'));
    await d.tap(const ValueKey('gear-dumbbells'));
    await d.shot('plan-dumbbells');
    await d.tap(const ValueKey('onboarding-next'));
    await d.tap(const ValueKey('onboarding-next'));
    await d.tap(const ValueKey('onboarding-look'), 40);
    await d.shot('today');
    expect(await tester.runAsync(() => d.db.getSetting(StarterPlanInstaller.chosenKey)), 'dumbbells');
    expect(await tester.runAsync(() => d.db.select(d.db.bodyWeights).get()), isEmpty);
    await d.close();
  });

  for (final (phone, text) in [('se', 1.0), ('se', 1.5), ('max', 1.0)]) {
    testWidgets('every step fits on $phone with text ×$text', (tester) async {
      final d = await AppDriver.open(tester, '$phone-$text', onboarded: false, phone: phone, text: text);
      await d.shot('meet');
      await d.tap(const ValueKey('onboarding-start'));
      await d.shot('weight');
      for (final s in ['plan', 'access', 'ready']) {
        await d.tap(const ValueKey('onboarding-next'));
        await d.shot(s);
      }
      await d.close();
    });
  }
}
