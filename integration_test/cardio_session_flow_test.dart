import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/providers.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_plan_repository.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/data/workoutkit_service.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/max_hr.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/domain/starting_level.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';

import 'harness.dart';

Future<void> _seedPlan(AppHarness h, WidgetTester tester, DateTime today) async {
  final q = Questionnaire(
    healthGoals: const {HealthGoal.generalHealth},
    runAbility: RunAbility.fiveTo15,
    sessionsPerWeek: 3,
    preferredWeekdays: {today.weekday, (today.weekday + 1) % 7 + 1, (today.weekday + 3) % 7 + 1},
    equipment: const Equipment(outdoor: false, bike: true, elliptical: true, stairMachine: true),
  );
  await tester.runAsync(() async {
    await h.db!.putSetting(CardioPlanSpec.kQuestionnaire, q.encode());
    await h.db!.putSetting(CardioPlanSpec.kLevel, '5');
    await h.db!.putSetting(CardioPlanSpec.kStart, DateTime(today.year, today.month, today.day).toIso8601String());
    await h.db!.putSetting('cardio_guide_seen', 'true');
  });
}

/// A Health source whose workout list the test fills when "the Watch" saves its workout.
class _Health extends FakeCardioHealthSource {
  _Health({super.profileValue, super.vo2, super.rhr, super.hrSource});
  List<CardioWorkout> mine = [];

  @override
  Future<List<CardioWorkout>> workouts(DateTime from, DateTime to, {bool withHr = false}) async => mine;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Option picker → send to the Watch → "Start it on your Watch" → results from the Watch workout in Health → rating → adaptation', (tester) async {
    final h = AppHarness(tester);
    final start = DateTime.now();
    var now = DateTime(start.year, start.month, start.day, 8);
    final kit = FakeWorkoutKitService();
    final fake = _Health(
      profileValue: CardioProfile(dateOfBirth: DateTime(start.year - 30, 1, 1), sex: BiologicalSex.male),
      vo2: 45,
      rhr: 60,
      // 145 bpm all the time: the easy range (Zone 2) for this user.
      hrSource: (from, to) => [for (var t = from; t.isBefore(to); t = t.add(const Duration(seconds: 5))) HrSample(t, 145)],
    );
    await h.launchFresh(overrides: [
      cardioHealthSourceProvider.overrideWithValue(fake),
      clockProvider.overrideWithValue(() => now),
      workoutKitServiceProvider.overrideWithValue(kit),
    ]);
    await h.onboard();
    await _seedPlan(h, tester, now);

    // Today's card → Start opens the prep screen with the three intensity choices.
    await h.tap(find.byKey(const ValueKey('tab-cardio')));
    await h.waitFor(find.byKey(const ValueKey('cardio-start')), reason: 'a session today', scroll: false);
    await h.tap(find.byKey(const ValueKey('cardio-start')));
    await h.waitFor(find.byKey(const ValueKey('prep-title')), reason: 'prep screen');
    expect(find.byKey(const ValueKey('prep-opt-planned')), findsOneWidget);
    expect(find.byKey(const ValueKey('prep-opt-push')), findsOneWidget);
    // Nothing to adjust today (no readiness data): Optimized merges into Planned, which is preselected.
    expect(find.byKey(const ValueKey('prep-opt-optimized')), findsNothing);
    expect(find.text("Planned (you're good to go)"), findsOneWidget);
    expect((tester.widget(find.byKey(const ValueKey('prep-hard'))) as Text).data, contains('bpm'));
    await h.shot('cardio-option-picker');

    // Push harder: one lever, with what it does to the week.
    await h.tap(find.byKey(const ValueKey('prep-opt-push')));
    expect(find.byKey(const ValueKey('prep-opt-push-why')), findsOneWidget);
    expect(find.byKey(const ValueKey('prep-opt-push-week')), findsOneWidget);
    await h.shot('cardio-option-picker-push');

    // Switching machine keeps the goal and says what changes.
    await h.tap(find.byKey(const ValueKey('prep-m-elliptical')));
    expect(find.byKey(const ValueKey('prep-conversion-note')), findsOneWidget);
    expect((tester.widget(find.byKey(const ValueKey('prep-conversion-note'))) as Text).data, contains('lower impact'));

    // Send it: scheduled with WorkoutKit, then the instructions.
    await h.tap(find.byKey(const ValueKey('prep-send')));
    await h.waitFor(find.byKey(const ValueKey('watch-name')), reason: 'Start it on your Watch', scroll: false);
    expect(kit.scheduled.length, 1);
    expect((tester.widget(find.byKey(const ValueKey('watch-name'))) as Text).data, startsWith('Spotter ·'));
    for (var n = 1; n <= 4; n++) {
      expect(find.byKey(ValueKey('watch-instruction-$n')), findsOneWidget);
    }
    expect((tester.widget(find.byKey(const ValueKey('watch-summary'))) as Text).data, contains('Push harder'));
    await h.shot('cardio-watch-instructions');
    await h.waitFor(find.byKey(const ValueKey('watch-steps')), reason: 'the steps list');
    await h.shot('cardio-watch-steps');
    await h.waitFor(find.byKey(const ValueKey('watch-truth')), reason: 'the Watch is the source of truth');

    // The follow-along is optional and the person starts it.
    expect(find.byKey(const ValueKey('watch-follow')), findsNothing);
    await h.waitFor(find.byKey(const ValueKey('watch-follow-start')), reason: 'follow-along');
    await h.tap(find.byKey(const ValueKey('watch-follow-start')));
    await h.waitFor(find.byKey(const ValueKey('watch-follow-step')), reason: 'follow-along running', scroll: false);
    await h.shot('cardio-watch-follow-along');

    // Back to the Cardio tab: the running session is offered again (and nothing is scheduled twice).
    await h.tap(find.byKey(const ValueKey('watch-close')));
    await h.waitFor(find.byKey(const ValueKey('cardio-resume')), reason: 'resume the Watch session', scroll: false);
    await h.tap(find.byKey(const ValueKey('cardio-resume')));
    await h.waitFor(find.byKey(const ValueKey('watch-done')), reason: 'instructions again', scroll: false);
    expect(kit.scheduled.length, 1);

    // "I'm done" before the Watch workout is in Health: it waits and keeps looking.
    await h.tap(find.byKey(const ValueKey('watch-done')));
    await h.waitFor(find.byKey(const ValueKey('watch-waiting')), reason: 'waiting for the Watch workout');
    await h.shot('cardio-watch-waiting');

    // The Watch saves its workout: the session is read from Health (time, heart rate), and the scheduled workout is removed.
    final planned = (await tester.runAsync(() => h.db!.select(h.db!.cardioSessions).get()))!.single.plannedSeconds;
    final from = now.add(const Duration(minutes: 8));
    final to = from.add(Duration(seconds: planned));
    fake.mine = [
      CardioWorkout(id: 'hk-1', type: 'elliptical', start: from, end: to, hr: [for (var t = from; t.isBefore(to); t = t.add(const Duration(seconds: 5))) HrSample(t, 145)]),
    ];
    now = to.add(const Duration(minutes: 2));
    await h.tap(find.byKey(const ValueKey('watch-done')));

    // The after-session flow: Calculating → Session complete → How did it feel → Engine → (Streak) → Home.
    await h.waitFor(find.byKey(const ValueKey('complete-title')), reason: 'session complete', scroll: false);
    expect(kit.scheduled, isEmpty, reason: 'the scheduled workout is removed when the session is finished');
    await h.waitFor(find.byKey(const ValueKey('after-continue')), reason: 'the complete show is over', scroll: false, timeout: const Duration(seconds: 15));
    expect(find.byKey(const ValueKey('complete-pct')), findsOneWidget);
    await h.tap(find.byKey(const ValueKey('after-continue')));
    await h.waitFor(find.byKey(const ValueKey('rating-title')), reason: 'rating', scroll: false);
    expect(find.byKey(const ValueKey('result-adaptation')), findsNothing, reason: 'shown after rating');
    await h.tap(find.byKey(const ValueKey('rate-easy')));
    await h.waitFor(find.byKey(const ValueKey('result-adaptation')), reason: 'adaptation after rating', scroll: false);
    final why = find.byKey(const ValueKey('result-reason')).evaluate().isNotEmpty ? find.byKey(const ValueKey('result-reason')) : find.byKey(const ValueKey('result-message'));
    expect((tester.widget(why) as Text).data!.toLowerCase(), contains('easy'));
    await h.shot('cardio-result-adaptation');

    // The stored session carries the Watch's workout, the chosen intensity, the rating and the heart-rate results.
    final rows = (await tester.runAsync(() => h.db!.select(h.db!.cardioSessions).get()))!;
    expect(rows.single.status, 'finished');
    expect(rows.single.source, 'watch');
    expect(rows.single.healthWorkoutId, 'hk-1');
    expect(rows.single.stepsJson, contains('"intensity":"push"'));
    expect(rows.single.rating, 'easy');
    expect(rows.single.actualModality, 'elliptical');
    expect(rows.single.avgHr, closeTo(145, 1));

    // Through the remaining steps to Home.
    for (var i = 0; i < 4; i++) {
      await h.waitFor(find.byKey(const ValueKey('after-continue')), reason: 'continue', scroll: false, timeout: const Duration(seconds: 20));
      await h.tap(find.byKey(const ValueKey('after-continue')));
      await h.settle(6);
      if (find.byKey(const ValueKey('home-cardio')).evaluate().isNotEmpty) break;
    }
    await h.waitFor(find.byKey(const ValueKey('home-cardio')), reason: 'Home after the flow', scroll: false);
    await h.tap(find.byKey(const ValueKey('tab-cardio')));
    await h.scrollToTop();
    await h.waitFor(find.text('Cardio done for today. Nice work.'), reason: 'today is done', scroll: false);
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
