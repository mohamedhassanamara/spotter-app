import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/domain/max_hr.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';

import 'harness.dart';

import '../test/support/fake_cardio.dart';

/// Cardio without a plan: a (fake) Health workout is imported from the Cardio tab, its details page shows the score and the zones, and the day
/// counts once for the streak. `--dart-define=SHOTS_DIR=…` writes the screenshots (docs/screenshots/cardio-lite).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Health import (fake) → imported list → session details → the streak counts the day once', (tester) async {
    final h = AppHarness(tester);
    final now = DateTime.now();
    // Two workouts the same morning (the day must count once), one older one, a swim a week ago.
    final today = DateTime(now.year, now.month, now.day);
    final start = today.add(const Duration(minutes: 55));
    final end = start.add(const Duration(minutes: 45));
    final earlier = today.add(const Duration(minutes: 5));
    HealthWorkout w(String id, String type, String label, DateTime s, int min) => HealthWorkout(id: id, type: type, label: label, kind: 'cardio', start: s, end: s.add(Duration(minutes: min)), avgHr: 142, kcal: 380);
    final fake = FakeCardioHealthSource(
      profileValue: CardioProfile(dateOfBirth: DateTime(now.year - 30, 1, 1), sex: BiologicalSex.male),
      vo2: 50,
      rhr: 54,
      hrr: 28,
      healthWorkouts: [
        w('it-run', 'running', 'Running', start, 45),
        w('it-ride', 'cycling', 'Cycling', earlier, 60),
        w('it-swim', 'swimming', 'Swimming', earlier.subtract(const Duration(days: 7)), 30),
        HealthWorkout(id: 'it-lift', type: 'strength', label: 'Traditional Strength Training', kind: 'strength', start: start.add(const Duration(hours: 5)), end: start.add(const Duration(hours: 6)), source: 'watch'),
      ],
      workoutList: [
        CardioWorkout(id: 'it-run', type: 'running', start: start, end: end, hr: [
          for (var s = 0; s < 45 * 60; s += 5) HrSample(start.add(Duration(seconds: s)), s < 300 ? 125 + s / 20 : 146 + (s % 60) / 15),
        ]),
        CardioWorkout(id: 'it-ride', type: 'cycling', start: earlier, end: earlier.add(const Duration(hours: 1)), hr: [
          for (var s = 0; s < 3600; s += 5) HrSample(earlier.add(Duration(seconds: s)), 135 + (s % 120) / 20),
        ]),
      ],
      hrSource: (from, to) => [
        for (var t = from; t.isBefore(to); t = t.add(const Duration(seconds: 5))) HrSample(t, 146 + (t.second % 12) / 3),
      ],
    );
    await h.launchFresh(overrides: [cardioHealthSourceProvider.overrideWithValue(fake)]);
    await h.onboard();

    // The Cardio tab: snapshot, engine, import, no sessions yet.
    await h.tap(find.byKey(const ValueKey('tab-cardio')));
    await h.waitFor(find.byKey(const ValueKey('stat-vo2')), reason: 'Fitness snapshot');
    await h.waitFor(find.byKey(const ValueKey('stat-vo2-rating')), reason: 'a rating for VO2 max');
    expect(find.byKey(const ValueKey('cardio-engine')), findsOneWidget);
    await h.waitFor(find.byKey(const ValueKey('cardio-import-suggestion')), reason: 'new workouts in Health');
    await h.shot('01-cardio-tab');
    await h.waitFor(find.byKey(const ValueKey('cardio-empty')), reason: 'no sessions yet');
    await h.scrollToTop();

    // Import: every type but strength is listed; select two and import.
    await h.tap(find.byKey(const ValueKey('cardio-import')));
    await h.waitFor(find.byKey(const ValueKey('import-it-run')), reason: 'import list');
    expect(find.byKey(const ValueKey('import-it-ride')), findsOneWidget);
    expect(find.byKey(const ValueKey('import-it-swim')), findsOneWidget, reason: 'any type');
    expect(find.byKey(const ValueKey('import-it-lift')), findsNothing, reason: 'strength is never offered');
    await h.shot('02-import-list');
    await h.tap(find.byKey(const ValueKey('import-check-it-run')));
    await h.tap(find.byKey(const ValueKey('import-check-it-ride')));
    await h.tap(find.byKey(const ValueKey('import-go')));
    await h.waitFor(find.byKey(const ValueKey('cardio-sessions')), reason: 'back on the Cardio tab with the sessions', timeout: const Duration(seconds: 90));
    expect(find.textContaining('Imported 2'), findsOneWidget, reason: 'the confirmation');
    await h.scrollToTop();
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

    // The list: newest first, with a score label per row, and a filter by type.
    final rows = (await tester.runAsync(() => h.db!.select(h.db!.importedSessions).get()))!;
    expect(rows.map((r) => r.healthWorkoutId).toSet(), {'it-run', 'it-ride'});
    final run = rows.firstWhere((r) => r.healthWorkoutId == 'it-run');
    await h.waitFor(find.byKey(ValueKey('session-label-${run.id}')), reason: 'score label on the row');
    await h.shot('03-imported-list');

    // Idempotent: the imported workouts are no longer offered.
    await h.tap(find.byKey(const ValueKey('cardio-import')));
    await h.waitFor(find.byKey(const ValueKey('import-it-swim')), reason: 'only the swim is left');
    expect(find.byKey(const ValueKey('import-it-run')), findsNothing);
    await tester.pageBack();
    await h.settle();

    // Details: score, label, feedback, zones, graph.
    await h.waitFor(find.byKey(ValueKey('session-${run.id}')), reason: 'run row');
    await h.tap(find.byKey(ValueKey('session-${run.id}')));
    await h.waitFor(find.byKey(const ValueKey('details-score')), reason: 'session details');
    expect(find.byKey(const ValueKey('details-feedback')), findsOneWidget);
    await h.waitFor(find.byKey(const ValueKey('details-zones')), reason: 'zone breakdown');
    await h.shot('04-session-details');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
    await h.settle(4);
    await h.shot('05-session-details-graph');
    await h.tap(find.byKey(const ValueKey('rate-justRight')));
    await tester.pageBack();
    await h.settle();

    // The streak: both imported sessions are on today, and today counts once.
    final days = {for (final r in rows) DateTime(r.startedAt.year, r.startedAt.month, r.startedAt.day)};
    expect(days.length, 1, reason: 'two records on one calendar day');
    expect(container.read(dayStreakProvider)!.days, 1, reason: 'one day, one streak day');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
