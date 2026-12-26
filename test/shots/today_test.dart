import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/program/data/starter_plan_installer.dart';
import 'package:spotter/features/program/domain/starter_plans.dart';

import '../golden/golden_helpers.dart';
import 'app_driver.dart';

void main() {
  setUpAll(loadGoldenFonts);

  testWidgets('Today with nothing yet', (tester) async {
    final d = await AppDriver.open(tester, 'today-empty');
    await d.shot('top');
    await d.close();
  });

  testWidgets('Today with three weeks behind it', (tester) async {
    final d = await AppDriver.open(tester, 'today', history: someHistory, seed: (db, now) => StarterPlanInstaller(db).install(StarterPlan.upperLower, now: now));
    await d.shot('top');
    await d.scroll(500);
    await d.shot('bottom');
    await d.tap(const ValueKey('home-body'));
    await d.shot('body-sheet');
    await d.close();
  });

  testWidgets('Train', (tester) async {
    final d = await AppDriver.open(tester, 'train', history: someHistory, seed: (db, now) => StarterPlanInstaller(db).install(StarterPlan.upperLower, now: now));
    await d.go('/train');
    await d.shot('plan');
    await d.tap('Exercises');
    await d.shot('library');
    await d.close();
    final e = await AppDriver.open(tester, 'train-empty');
    await e.go('/train');
    await e.shot('plan');
    await e.tap(const ValueKey('train-choose-plan'));
    await e.shot('plans');
    await e.tap(const ValueKey('add-full_body'));
    await e.shot('added');
    await e.close();
  });

}
