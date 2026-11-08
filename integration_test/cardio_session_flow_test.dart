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
    await h.tap(find.byKey(const ValueKey('tab-cardio')));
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
    await h.scrollToTop(); // the list scrolled to the chip: the title is built lazily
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
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1300)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const ValueKey('live-step-check')), findsOneWidget, reason: 'a checkmark bursts on the step indicator when the warm-up ends');
    await h.shot('cardio-session-step-check');
    await h.settle(6);
    expect((tester.widget(find.byKey(const ValueKey('live-step-name'))) as Text).data, 'Easy');
    expect(find.byKey(const ValueKey('live-progress')), findsOneWidget);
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

    // Minimize: the session keeps running and the live workout bar brings it back.
    await h.tap(find.byKey(const ValueKey('live-minimize')));
    await h.waitFor(find.byKey(const ValueKey('mini-cardio-bar')), reason: 'live bar for the running session', scroll: false);
    expect(find.byKey(const ValueKey('live-step-name')), findsNothing, reason: 'the live screen is closed');
    await h.shot('cardio-session-minimized');
    await h.tap(find.byKey(const ValueKey('mini-cardio-bar')));
    await h.waitFor(find.byKey(const ValueKey('live-step-name')), reason: 'back in the session', scroll: false);

    // The machine level is recorded for level learning.
    await h.tap(find.byKey(const ValueKey('live-level-plus')));
    expect((tester.widget(find.byKey(const ValueKey('live-level'))) as Text).data, 'Level 6');

    // Time runs out → Done.
    now = now.add(const Duration(hours: 2));
    await tickSeconds();
    await h.waitFor(find.text('Done!'), reason: 'planned time is up', scroll: false);
    await h.tap(find.byKey(const ValueKey('live-finish')));

    // The after-session flow: Calculating → Session complete → How did it feel → Engine → (Streak) → Home.
    await h.waitFor(find.byKey(const ValueKey('complete-title')), reason: 'session complete', scroll: false);
    await h.waitFor(find.byKey(const ValueKey('after-continue')), reason: 'the complete show is over', scroll: false, timeout: const Duration(seconds: 15));
    expect(find.byKey(const ValueKey('complete-pct')), findsOneWidget);
    await h.tap(find.byKey(const ValueKey('after-continue')));
    await h.waitFor(find.byKey(const ValueKey('rating-title')), reason: 'rating', scroll: false);
    expect(find.byKey(const ValueKey('result-adaptation')), findsNothing, reason: 'shown after rating');
    await h.tap(find.byKey(const ValueKey('rate-easy')));
    await h.waitFor(find.byKey(const ValueKey('result-adaptation')), reason: 'adaptation after rating', scroll: false);
    final why = find.byKey(const ValueKey('result-reason')).evaluate().isNotEmpty ? find.byKey(const ValueKey('result-reason')) : find.byKey(const ValueKey('result-message'));
    expect((tester.widget(why) as Text).data!.toLowerCase(), contains('easy'));
    expect((tester.widget(find.byKey(const ValueKey('result-message'))) as Text).data, isNotEmpty);
    await h.shot('cardio-result-adaptation');

    // The stored session carries the rating and the level.
    final rows = (await tester.runAsync(() => h.db!.select(h.db!.cardioSessions).get()))!;
    expect(rows.single.status, 'finished');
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
