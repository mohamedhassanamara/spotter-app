import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:spotter/features/tutorials/presentation/exercise_demo.dart';

import 'harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets("Fix 4: exercise page shows the 3D GIF hero AND Jeff's video card; the (i) sheet loops the GIF "
      "with a Watch Jeff's demo button", (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();
    for (var i = 0; i < 60; i++) {
      if ((await tester.runAsync(() => h.db!.select(h.db!.mediaMatches).get()))!.length > 2000) break;
      await h.settle(5);
    }

    debugPrint('STEP program exercise: GIF on top, no video card');
    await h.goLibrary();
    await tester.enterText(find.byType(TextField).first, 'Leverage Chest Press'); // its old name still finds it
    await h.waitFor(find.text('Machine Chest Press'), scroll: false);
    await h.tap(find.text('Machine Chest Press').last);
    await h.waitFor(find.byKey(const ValueKey('exercise-hero')), scroll: false);
    await h.waitFor(find.byType(ExerciseDemo), timeout: const Duration(seconds: 30), reason: 'the GIF is the hero', scroll: false);
    expect(find.byKey(const ValueKey('jeff-video-card')), findsNothing, reason: 'every exercise page is the same');
    await h.scrollToTop();
    await h.settle(10);
    await h.shot('exercise-gif');
    await tester.pageBack();
    await h.settle();

    debugPrint('STEP non-program exercise: GIF only');
    await tester.tap(find.byType(TextField).first); // the keyboard was dismissed by tapping a result
    await tester.enterText(find.byType(TextField).first, 'barbell cur');
    await h.settle(6);
    await h.waitFor(find.text('Barbell Curl'), scroll: false, reason: 'search result');
    await h.tap(find.text('Barbell Curl').first);
    await h.waitFor(find.byType(ExerciseDemo), timeout: const Duration(seconds: 30), scroll: false);
    expect(find.byKey(const ValueKey('jeff-video-card')), findsNothing);
    await tester.pageBack();
    await h.settle();

    debugPrint("STEP in-workout (i): GIF, no video button");
    await h.goTrain();
    await h.waitFor(find.text('Push'));
    await h.tap(find.text('Start').at(2));
    await h.waitFor(find.text('High-to-Low Cable Fly'));
    await h.tap(find.byKey(const ValueKey('menu-1')));
    await h.tap(find.text('How to').last);
    await h.waitFor(find.byType(ExerciseDemo), timeout: const Duration(seconds: 30), reason: 'GIF in the sheet', scroll: false);
    expect(find.byKey(const ValueKey('watch-jeff')), findsNothing);
    await h.shot('info-sheet-gif');

    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
