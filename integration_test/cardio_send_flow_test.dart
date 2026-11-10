import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/providers.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/data/workoutkit_service.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';
import 'package:spotter/features/cardio/domain/workout_match.dart';

import 'harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  /// Plan with Wednesday (today), Thursday and Sunday, then open Wednesday's session on the prep screen.
  Future<void> toPrep(AppHarness h) async {
    await h.onboard();
    await h.tap(find.byKey(const ValueKey('home-cardio')));
    await h.tap(find.byKey(const ValueKey('cardio-setup')));
    await h.tap(find.byKey(const ValueKey('q-goal-distance')));
    await h.tap(find.byKey(const ValueKey('q-race-r5k')));
    await h.tap(find.byKey(const ValueKey('q-next')));
    await h.tap(find.byKey(const ValueKey('q-run-none')));
    await h.tap(find.byKey(const ValueKey('q-recency-overSix')));
    await h.tap(find.byKey(const ValueKey('q-smoking-never')));
    await h.tap(find.byKey(const ValueKey('q-next')));
    await h.tap(find.byKey(const ValueKey('q-next')));
    for (final d in [3, 4, 7]) {
      await h.tap(find.byKey(ValueKey('q-day-$d')));
    }
    await h.tap(find.byKey(const ValueKey('q-next')));
    await h.tap(find.byKey(const ValueKey('q-next')));
    await h.waitFor(find.byKey(const ValueKey('q-create')), reason: 'review');
    await h.tap(find.byKey(const ValueKey('q-create')));
    await h.waitFor(find.byKey(const ValueKey('guide-pages')), reason: 'explainer');
    await h.tap(find.byKey(const ValueKey('guide-close')));
    await h.waitFor(find.byKey(const ValueKey('cardio-start')), reason: "today's session");
    await h.tap(find.byKey(const ValueKey('cardio-start')));
    await h.waitFor(find.byKey(const ValueKey('prep-title')), reason: 'prep screen');
  }

  /// A Health workout of the session's machine that appears after the person ended it on the Watch.
  Future<HealthWorkout> recorded(WidgetTester tester, AppHarness h, DateTime start) async {
    final row = (await tester.runAsync(() => h.db!.select(h.db!.cardioSessions).getSingle()))!;
    final type = acceptedWorkoutTypes(CardioModality.fromName(row.modality)!).first;
    return HealthWorkout(id: 'hk-1', type: type, label: 'Workout', kind: 'cardio', start: start, end: start.add(const Duration(minutes: 30)), avgHr: 146);
  }

  FakeCardioHealthSource health(List<HealthWorkout> list) =>
      FakeCardioHealthSource(profileValue: CardioProfile(dateOfBirth: DateTime(1996, 1, 1), sex: BiologicalSex.male), vo2: 38, rhr: 62, healthWorkouts: list);

  testWidgets('Send to Watch → in progress → Health workout appears → find and link → results → session done', (tester) async {
    final h = AppHarness(tester);
    final now = DateTime(2026, 11, 11, 10);
    final list = <HealthWorkout>[];
    final kit = FakeWorkoutKitService()..auth = 'notDetermined';
    await h.launchFresh(overrides: [cardioHealthSourceProvider.overrideWithValue(health(list)), workoutKitServiceProvider.overrideWithValue(kit), clockProvider.overrideWithValue(() => now)]);
    await toPrep(h);

    // Pick an option and send: a short explanation comes before the system's permission sheet.
    await h.tap(find.byKey(const ValueKey('prep-opt-planned')));
    await h.tap(find.byKey(const ValueKey('prep-watch')));
    await h.waitFor(find.byKey(const ValueKey('prep-auth-continue')), reason: 'explanation before the permission', scroll: false);
    await h.tap(find.byKey(const ValueKey('prep-auth-continue')));
    await h.waitFor(find.byKey(const ValueKey('session-status-sent')), reason: 'Sent to your Watch', scroll: false);
    expect(kit.requested, 1);
    expect(kit.scheduled.length, 1);
    expect(find.textContaining('find "Spotter ·'), findsOneWidget, reason: 'the workout name and where to start it');
    await h.shot('sent');

    // In progress on the Cardio tab and Home.
    await h.tap(find.byKey(const ValueKey('session-find')));
    await h.waitFor(find.byKey(const ValueKey('find-none')), reason: 'nothing in Health yet', scroll: false);
    await h.shot('find-none');
    list.add(await recorded(tester, h, DateTime(2026, 11, 11, 10, 5)));
    await h.tap(find.byKey(const ValueKey('find-retry')));
    await h.waitFor(find.byKey(const ValueKey('find-one')), reason: 'the workout is found', scroll: false);
    await h.shot('find-one');
    await h.tap(find.byKey(const ValueKey('find-link')));
    await h.waitFor(find.byKey(const ValueKey('complete-title')), reason: 'results', scroll: false);
    await h.waitFor(find.byKey(const ValueKey('after-skip')), reason: 'results flow', scroll: false);
    await h.tap(find.byKey(const ValueKey('after-skip')));

    final rows = (await tester.runAsync(() => h.db!.select(h.db!.cardioSessions).get()))!;
    expect(rows.length, 1);
    expect(rows.single.status, 'finished');
    expect(rows.single.healthWorkoutId, 'hk-1');
    expect(rows.single.source, 'health');
    expect(kit.removedLog, isEmpty, reason: 'nothing is removed from the Watch unless the setting is on');
    await h.tap(find.byKey(const ValueKey('tab-cardio')));
    expect(find.byKey(const ValueKey('cardio-in-progress')), findsNothing);
    await h.expectNoLoggedErrors();
    await h.dispose();
  });

  testWidgets('Permission denied → recipe → start by hand → "I\'m starting it now" → find and link', (tester) async {
    final h = AppHarness(tester);
    var now = DateTime(2026, 11, 11, 10);
    final list = <HealthWorkout>[];
    final kit = FakeWorkoutKitService()..auth = 'denied';
    await h.launchFresh(overrides: [cardioHealthSourceProvider.overrideWithValue(health(list)), workoutKitServiceProvider.overrideWithValue(kit), clockProvider.overrideWithValue(() => now)]);
    await toPrep(h);
    await h.tap(find.byKey(const ValueKey('prep-watch')));
    await h.waitFor(find.byKey(const ValueKey('session-status-failed')), reason: 'a clear message, not a dead end', scroll: false);
    expect(find.byKey(const ValueKey('session-fail-reason')), findsOneWidget);
    expect(kit.scheduled, isEmpty);
    await h.waitFor(find.byKey(const ValueKey('session-recipe')), reason: 'the recipe', scroll: false);
    expect(find.byKey(const ValueKey('recipe-step-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('recipe-copy')), findsOneWidget);
    await h.shot('recipe');

    await h.tap(find.byKey(const ValueKey('session-starting')));
    expect(find.byKey(const ValueKey('session-starting')), findsNothing, reason: 'tapped once');
    list.add(await recorded(tester, h, DateTime(2026, 11, 11, 10, 2)));
    now = DateTime(2026, 11, 11, 10, 40); // the workout is over
    await h.tap(find.byKey(const ValueKey('session-find')));
    await h.waitFor(find.byKey(const ValueKey('find-one')), reason: 'found inside the window from the tap', scroll: false);
    await h.tap(find.byKey(const ValueKey('find-link')));
    await h.waitFor(find.byKey(const ValueKey('complete-title')), reason: 'results', scroll: false);
    await h.waitFor(find.byKey(const ValueKey('after-skip')), reason: 'results flow', scroll: false);
    await h.tap(find.byKey(const ValueKey('after-skip')));
    final row = (await tester.runAsync(() => h.db!.select(h.db!.cardioSessions).getSingle()))!;
    expect(row.status, 'finished');
    expect(row.healthWorkoutId, 'hk-1');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
