import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/workout/data/routine_repository.dart';
import 'package:spotter/features/tutorials/presentation/exercise_demo.dart';

import 'harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets("The exercise page and the (i) sheet show the movement; no video card", (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();

    debugPrint('STEP program exercise: the movement on top, no video card');
    await h.goLibrary();
    await tester.enterText(find.byType(TextField).first, 'Leverage Chest Press'); // its old name still finds it
    await h.waitFor(find.text('Machine Chest Press'), scroll: false);
    await h.tap(find.text('Machine Chest Press').last);
    await h.waitFor(find.byKey(const ValueKey('exercise-hero')), scroll: false);
    await h.waitFor(find.byType(ExerciseDemo), timeout: const Duration(seconds: 30), reason: 'the movement is the hero', scroll: false);
    expect(find.byKey(const ValueKey('jeff-video-card')), findsNothing, reason: 'every exercise page is the same');
    await h.scrollToTop();
    await h.settle(10);
    await h.shot('exercise-movement');
    await tester.pageBack();
    await h.settle();

    debugPrint('STEP non-program exercise: the movement only');
    await tester.tap(find.byType(TextField).first); // the keyboard was dismissed by tapping a result
    await tester.enterText(find.byType(TextField).first, 'barbell cur');
    await h.settle(6);
    await h.waitFor(find.text('Barbell Curl'), scroll: false, reason: 'search result');
    await h.tap(find.text('Barbell Curl').first);
    await h.waitFor(find.byType(ExerciseDemo), timeout: const Duration(seconds: 30), scroll: false);
    expect(find.byKey(const ValueKey('jeff-video-card')), findsNothing);
    await tester.pageBack();
    await h.settle();

    debugPrint("STEP in-workout (i): the movement, no video button");
    await tester.runAsync(() async {
      final db = h.db!, routines = RoutineRepository(db);
      final catalog = await ExerciseRepository(db).watchCatalog().first, id = await routines.create('Mine');
      await routines.addExercise(id, catalog['Barbell_Squat']!, const SettingsModel());
      await routines.addExercise(id, catalog['Pullups']!, const SettingsModel());
    });
    await h.goTrain();
    await h.waitFor(find.text('Mine'));
    await h.tap(find.text('Start').first);
    await h.waitFor(find.text('Pull-Up'));
    await h.tap(find.byKey(const ValueKey('menu-1')));
    await h.tap(find.text('How to').last);
    await h.waitFor(find.byType(ExerciseDemo), timeout: const Duration(seconds: 30), reason: 'the movement in the sheet', scroll: false);
    expect(find.byKey(const ValueKey('watch-jeff')), findsNothing);
    await h.shot('info-sheet-gif');

    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
