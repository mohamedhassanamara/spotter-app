import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/library/presentation/exercise_thumb.dart';

import 'harness.dart';

/// No thumbnail may come from the network: only our own picture (an asset) or the generated figure.
void _expectNoPhotoThumbs() {
  final network = find.descendant(
    of: find.byType(ExerciseThumb),
    matching: find.byWidgetPredicate((w) => w is Image && w.image is! AssetImage && w.image is! ResizeImage),
  );
  expect(network, findsNothing, reason: 'thumbnails are never downloaded photos');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Fix 3: thumbnails are our own pictures or generated muscle figures everywhere; no photos', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();
    final db = h.db!;

    final catalog = (await tester.runAsync(() => ExerciseRepository(db).watchCatalog().first))!;
    final drawn = catalog['edbv1_25GPyDY']!;
    // An exercise someone added: the silhouette everywhere.
    final own = await tester.runAsync(() => ExerciseRepository(db).createCustom(name: 'My own press', primaryMuscles: ['chest'], secondaryMuscles: [], equipment: 'machine', compound: true));
    final added = (await tester.runAsync(() => ExerciseRepository(db).byId(own!)))!;
    debugPrint('custom exercise: ${added.name}');

    debugPrint('STEP library: our picture for ${drawn.name}');
    await h.goLibrary();
    await tester.enterText(find.byType(TextField).first, drawn.name);
    await h.settle(6);
    await h.waitFor(find.byKey(ValueKey('thumb-picture-${drawn.id}')), timeout: const Duration(seconds: 40), reason: 'our picture', scroll: false);
    _expectNoPhotoThumbs();

    debugPrint('STEP library: generated figure for the custom ${added.name}');
    await tester.enterText(find.byType(TextField).first, added.name);
    await h.settle(6);
    await h.waitFor(find.byKey(ValueKey('thumb-generated-${added.id}')), scroll: false);
    _expectNoPhotoThumbs();
    await h.shot('library-thumbs');

    debugPrint('STEP its page: generated demo on top, no photos anywhere');
    await h.tap(find.text(added.name).last);
    await h.waitFor(find.byKey(const ValueKey('demo-generated')), scroll: false);
    expect(find.byKey(const ValueKey('photos-section')), findsNothing);
    await h.scrollToTop();
    await tester.pageBack();
    await h.settle();

    // The logger, the routine cards and Home are in the golden tests.
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
