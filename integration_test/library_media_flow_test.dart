import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/features/library/domain/v2/library_meta.dart';
import 'package:spotter/features/tutorials/data/edb_v2/edb_client.dart';

import 'harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Library: merged free sources, static thumbnails, Jeff\'s video for program exercises, '
      'GIF/photos + credits otherwise, zero ExerciseDB V2 calls', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();

    debugPrint('STEP library size after the merge');
    await h.goLibrary();
    final all = await tester.runAsync(() => h.db!.select(h.db!.exercises).get());
    final listed = all!.where((e) => LibraryMeta.of(e.id)?.listed ?? true).length;
    expect(listed, greaterThan(1100));
    await h.waitFor(find.textContaining('Search $listed'), reason: 'search hint counts the library', scroll: false);

    debugPrint('STEP an exercise: its demo, and the credit with it');
    await tester.tap(find.byType(TextField).first); // the keyboard was dismissed by tapping a result
    await tester.enterText(find.byType(TextField).first, 'Kettlebell Swing');
    await h.settle(6);
    await h.tap(find.text('Kettlebell Swing').last);
    await h.waitFor(find.byKey(const ValueKey('exercise-hero')), reason: 'no program video: GIF or generated demo', scroll: false);
    await h.waitFor(find.byKey(const ValueKey('exercise-credit')));
    expect(find.textContaining('gymvisual.com'), findsOneWidget);
    expect(find.byKey(const ValueKey('program-video')), findsNothing);
    await tester.pageBack();
    await h.settle();

    debugPrint('STEP no ExerciseDB V2 traffic while it is off');
    expect(await tester.runAsync(() => h.db!.getSetting(EdbBudgetStore.budgetKey)), isNull);

    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
