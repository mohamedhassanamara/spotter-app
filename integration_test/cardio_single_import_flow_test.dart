import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/domain/max_hr.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';

import 'harness.dart';

import '../test/support/fake_cardio.dart';

/// Importing one Health workout opens its details page, drawn and tappable (it used to show a black screen until a tab switch). Back returns
/// to the Cardio tab, which is drawn too.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Import a single cardio workout → its details page shows', (tester) async {
    final h = AppHarness(tester);
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).add(const Duration(minutes: 30));
    final fake = FakeCardioHealthSource(
      profileValue: CardioProfile(dateOfBirth: DateTime(now.year - 30, 1, 1), sex: BiologicalSex.male),
      vo2: 50,
      rhr: 54,
      healthWorkouts: [HealthWorkout(id: 'one-run', type: 'running', label: 'Running', kind: 'cardio', start: start, end: start.add(const Duration(minutes: 30)), avgHr: 140, kcal: 300)],
      workoutList: [
        CardioWorkout(id: 'one-run', type: 'running', start: start, end: start.add(const Duration(minutes: 30)), hr: [
          for (var s = 0; s < 30 * 60; s += 5) HrSample(start.add(Duration(seconds: s)), 140 + (s % 60) / 15),
        ]),
      ],
    );
    await h.launchFresh(overrides: [cardioHealthSourceProvider.overrideWithValue(fake)]);
    await h.onboard();

    await h.tap(find.byKey(const ValueKey('tab-cardio')));
    await h.waitFor(find.byKey(const ValueKey('cardio-import')), reason: 'Import from Health');
    await h.tap(find.byKey(const ValueKey('cardio-import')));
    await h.waitFor(find.byKey(const ValueKey('import-one-run')), reason: 'import list');
    await h.tap(find.byKey(const ValueKey('import-check-one-run')));
    await h.tap(find.byKey(const ValueKey('import-go')));
    await h.waitFor(find.byKey(const ValueKey('details-title')), reason: 'details page', timeout: const Duration(seconds: 60));
    await h.settle(30);
    await h.shot('single-import-details');
    // The page must be the one on top: hittable, and with no other route over it.
    expect(find.byKey(const ValueKey('details-title')).hitTestable(), findsOneWidget, reason: 'details page is visible and on top');
    expect(find.text('Import from Health'), findsNothing, reason: 'the import page is gone');

    await tester.pageBack();
    await h.settle(30);
    await h.waitFor(find.byKey(const ValueKey('cardio-sessions')), reason: 'the Cardio tab with the session');
    expect(find.byKey(const ValueKey('cardio-sessions')).hitTestable(), findsOneWidget, reason: 'cardio tab drawn');
    await h.shot('single-import-back');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
