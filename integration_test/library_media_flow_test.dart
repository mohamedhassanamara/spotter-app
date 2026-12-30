import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/features/library/domain/v2/library_meta.dart';

import 'harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Library: the whole set is listed; an exercise shows its movement', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();

    debugPrint('STEP library size');
    await h.goLibrary();
    final all = await tester.runAsync(() => h.db!.select(h.db!.exercises).get());
    final listed = all!.where((e) => LibraryMeta.of(e.id)?.listed ?? true).length;
    expect(listed, greaterThan(1100));
    await h.waitFor(find.textContaining('Search $listed'), reason: 'search hint counts the library', scroll: false);

    debugPrint('STEP an exercise: its movement');
    await tester.tap(find.byType(TextField).first); // the keyboard was dismissed by tapping a result
    await tester.enterText(find.byType(TextField).first, 'Kettlebell Swing');
    await h.settle(6);
    await h.tap(find.text('Kettlebell Swing').last);
    await h.waitFor(find.byKey(const ValueKey('exercise-hero')), reason: 'the movement on top', scroll: false);
    await h.waitFor(find.byKey(const ValueKey('demo-picture')), reason: 'our own picture', scroll: false);
    expect(find.byKey(const ValueKey('program-video')), findsNothing);
    await tester.pageBack();
    await h.settle();

    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
