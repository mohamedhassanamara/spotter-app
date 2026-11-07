import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/providers.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_plan_repository.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/data/live_session_controller.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/live_session.dart';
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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Machine picker → converted session → phone-guided run → rating → adaptation shown', (tester) async {
    final h = AppHarness(tester);
    final start = DateTime.now();
    var now = DateTime(start.year, start.month, start.day, 8);
    final cues = <Cue>[];
    final fake = FakeCardioHealthSource(
      profileValue: CardioProfile(dateOfBirth: DateTime(start.year - 30, 1, 1), sex: BiologicalSex.male),
      vo2: 45,
      rhr: 60,
      // 145 bpm all the time: the easy range (Zone 2) for this user.
      hrSource: (from, to) => [for (var t = from; t.isBefore(to); t = t.add(const Duration(seconds: 5))) HrSample(t, 145)],
    );
    await h.launchFresh(overrides: [
      cardioHealthSourceProvider.overrideWithValue(fake),
      clockProvider.overrideWithValue(() => now),
      cueSinkProvider.overrideWithValue((cue, sound, haptics) => cues.add(cue)),
    ]);
    await h.onboard();
    await _seedPlan(h, tester, now);

    Future<void> tickSeconds() async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1300)));
      await h.settle(4);
    }

    // Today's card → Start opens the machine picker.
    await h.tap(find.byIcon(Icons.local_fire_department_outlined));
    await h.waitFor(find.byKey(const ValueKey('cardio-start')), reason: 'a session today', scroll: false);
    await h.tap(find.byKey(const ValueKey('cardio-start')));
    await h.waitFor(find.byKey(const ValueKey('prep-title')), reason: 'prep screen');
    expect((tester.widget(find.byKey(const ValueKey('prep-hard'))) as Text).data, contains('bpm'));
    await h.shot('cardio-machine-picker');

    // Switching machine keeps the goal and says what changes.
    final planned = (tester.widget(find.byKey(const ValueKey('prep-title'))) as Text).data!;
    final title = (planned);
    await h.tap(find.byKey(const ValueKey('prep-m-elliptical')));
    expect(find.byKey(const ValueKey('prep-conversion-note')), findsOneWidget);
    expect((tester.widget(find.byKey(const ValueKey('prep-conversion-note'))) as Text).data, contains('lower impact'));
    expect((tester.widget(find.byKey(const ValueKey('prep-title'))) as Text).data, title, reason: 'same time and effort');
    expect(find.byKey(const ValueKey('prep-level-hint')), findsOneWidget, reason: 'machines with levels: adjust until HR is in the range');

    // Apple Watch toggle: on a simulator there is no Watch, and the app says so instead of failing.
    await h.tap(find.byKey(const ValueKey('prep-watch')));
    await h.waitFor(find.textContaining('Watch workouts are not available here'), reason: 'honest watch status', scroll: false);
    await h.tap(find.byKey(const ValueKey('prep-watch')));
    await h.tap(find.byKey(const ValueKey('prep-start')));

    // The phone guide works with timers alone.
    await h.waitFor(find.byKey(const ValueKey('live-step-name')), reason: 'live screen', scroll: false);
    expect((tester.widget(find.byKey(const ValueKey('live-step-name'))) as Text).data, 'Warm up');
    expect((tester.widget(find.byKey(const ValueKey('live-step-timer'))) as Text).data, '05:00');
    await h.shot('cardio-session-warmup');
    now = now.add(const Duration(minutes: 6));
    await tickSeconds();
    expect((tester.widget(find.byKey(const ValueKey('live-step-name'))) as Text).data, 'Easy');
    expect(cues.any((c) => c.kind == CueKind.stepStart), isTrue, reason: 'a cue at the step change');
    expect((tester.widget(find.byKey(const ValueKey('live-target'))) as Text).data, contains('bpm'));
    expect(find.byKey(const ValueKey('live-hr')), findsOneWidget);
    await h.shot('cardio-session-easy');

    // Pause: time does not count while paused.
    final left = (tester.widget(find.byKey(const ValueKey('live-total-left'))) as Text).data!;
    await h.tap(find.byKey(const ValueKey('live-pause')));
    now = now.add(const Duration(minutes: 10));
    await tickSeconds();
    await h.tap(find.byKey(const ValueKey('live-pause')));
    await tickSeconds();
    expect((tester.widget(find.byKey(const ValueKey('live-total-left'))) as Text).data!.split(' ').first, left.split(' ').first, reason: 'the pause did not count');

    // The machine level is recorded for level learning.
    await h.tap(find.byKey(const ValueKey('live-level-plus')));
    expect((tester.widget(find.byKey(const ValueKey('live-level'))) as Text).data, 'Level 6');

    // Time runs out → Done.
    now = now.add(const Duration(hours: 2));
    await tickSeconds();
    await h.waitFor(find.text('Done!'), reason: 'planned time is up', scroll: false);
    await h.tap(find.byKey(const ValueKey('live-finish')));

    // Results, then a one-tap rating.
    await h.waitFor(find.byKey(const ValueKey('result-stats')), reason: 'results');
    expect(find.byKey(const ValueKey('result-in-zone')), findsOneWidget);
    await h.shot('cardio-result');
    expect(find.byKey(const ValueKey('result-adaptation')), findsNothing, reason: 'shown after rating');
    await h.tap(find.byKey(const ValueKey('rate-easy')));
    await h.waitFor(find.byKey(const ValueKey('result-adaptation')), reason: 'adaptation after rating');
    final reason = (tester.widget(find.byKey(const ValueKey('result-reason'))) as Text).data!;
    expect(reason, contains('easy'));
    expect((tester.widget(find.byKey(const ValueKey('result-message'))) as Text).data, isNotEmpty);
    await h.shot('cardio-result-adaptation');

    // The stored session carries the rating and the level.
    final rows = (await tester.runAsync(() => h.db!.select(h.db!.cardioSessions).get()))!;
    expect(rows.single.status, 'finished');
    expect(rows.single.rating, 'easy');
    expect(rows.single.actualModality, 'elliptical');
    expect(rows.single.avgHr, closeTo(145, 1));

    await h.tap(find.byKey(const ValueKey('result-done')));
    await h.scrollToTop();
    await h.waitFor(find.byKey(const ValueKey('cardio-today')), reason: 'back on the Cardio tab', scroll: false);
    await h.waitFor(find.text('Cardio done for today. Nice work.'), reason: 'today is done', scroll: false);
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
