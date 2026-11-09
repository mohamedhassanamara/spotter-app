import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/providers.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_plan_repository.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/data/cue_audio.dart';
import 'package:spotter/features/cardio/data/live_hr_source.dart';
import 'package:spotter/features/cardio/data/live_heart_rate.dart';
import 'package:spotter/features/cardio/domain/live_hr.dart';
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

  testWidgets('Machine picker → converted session → phone-guided run with live heart rate from Health → rating → adaptation shown', (tester) async {
    final h = AppHarness(tester);
    final start = DateTime.now();
    var now = DateTime(start.year, start.month, start.day, 8);
    final cues = <Cue>[];
    final liveHr = FakeLiveHrSource();
    final audio = FakeCueAudio();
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
      liveHrSourceProvider.overrideWithValue(liveHr),
      cueAudioProvider.overrideWithValue(audio),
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
    await h.waitFor(find.byKey(const ValueKey('prep-level-hint')), reason: 'machines with levels: adjust until HR is in the range'); // lazily built: scrolls to it
    expect(find.byKey(const ValueKey('prep-level-hint')), findsOneWidget);

    expect(find.byKey(const ValueKey('prep-watch')), findsNothing, reason: 'Spotter does not touch the Watch any more');
    await h.tap(find.byKey(const ValueKey('prep-start')));

    // The phone guide works with timers alone.
    await h.waitFor(find.byKey(const ValueKey('live-step-name')), reason: 'live screen', scroll: false);
    expect((tester.widget(find.byKey(const ValueKey('live-step-name'))) as Text).data, 'Warm up');
    expect((tester.widget(find.byKey(const ValueKey('live-step-timer'))) as Text).data, '05:00');
    // No heart rate yet: the screen says so and goes by feel and the timer.
    expect(find.byKey(const ValueKey('live-hr-compact')), findsOneWidget, reason: 'no heart rate: one quiet line instead of an empty hero');
    expect(find.byKey(const ValueKey('live-hr')), findsNothing);
    expect((tester.widget(find.byKey(const ValueKey('live-guidance'))) as Text).data, 'Go by feel and the timer');
    expect(liveHr.startedFrom, isNotNull, reason: 'the live heart-rate stream started with the session');
    await h.shot('cardio-session-warmup');
    now = now.add(const Duration(minutes: 6));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1300)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const ValueKey('live-step-check')), findsOneWidget, reason: 'a checkmark bursts on the step indicator when the warm-up ends');
    await h.shot('cardio-session-step-check');
    await h.settle(6);
    expect(audio.beeps + audio.lastBeeps, greaterThan(0), reason: 'the countdown beeps before the step ended');
    expect(find.byKey(const ValueKey('live-hr-hint')), findsOneWidget, reason: 'no sample after the first minute: start a workout on the Watch');
    expect((tester.widget(find.byKey(const ValueKey('live-step-name'))) as Text).data, 'Easy');
    expect(find.byKey(const ValueKey('live-progress')), findsOneWidget);
    expect(cues.any((c) => c.kind == CueKind.stepStart), isTrue, reason: 'a cue at the step change');
    expect((tester.widget(find.byKey(const ValueKey('live-target'))) as Text).data, contains('bpm'));
    expect(find.byKey(const ValueKey('live-hr-compact')), findsOneWidget);

    // A reading arrives from Health: in the easy range → "In zone ✓", the hint is gone, and the age is shown.
    void hr(double bpm, {int agoSeconds = 0}) =>
        liveHr.push(HrReading(at: now.subtract(Duration(seconds: agoSeconds)), arrivedAt: now.add(const Duration(seconds: 2)), bpm: bpm));
    hr(145, agoSeconds: 4);
    await tickSeconds();
    expect((tester.widget(find.byKey(const ValueKey('live-hr'))) as Text).data, '145');
    expect((tester.widget(find.byKey(const ValueKey('live-guidance'))) as Text).data, 'In zone ✓');
    expect(find.byKey(const ValueKey('live-hr-hint')), findsNothing);
    expect((tester.widget(find.byKey(const ValueKey('live-hr-age'))) as Text).data, startsWith('HR · '));
    expect((tester.widget(find.byKey(const ValueKey('live-zone-name'))) as Text).data, contains('Zone 2'));
    await h.shot('in-zone');
    await h.shot('cardio-session-easy');

    // Above the range: "Ease off", and it is said once ("Slow down").
    now = now.add(const Duration(seconds: 2));
    hr(172);
    await tickSeconds();
    expect((tester.widget(find.byKey(const ValueKey('live-guidance'))) as Text).data, startsWith('Ease off'));
    expect(audio.spoken, contains('Slow down'));
    await h.shot('out-of-zone');

    // No new reading for 30 s: it goes stale. The number is greyed, the age says so, the guidance goes by feel.
    now = now.add(const Duration(seconds: 30));
    await tickSeconds();
    expect((tester.widget(find.byKey(const ValueKey('live-guidance'))) as Text).data, 'Go by feel and the timer');
    expect((tester.widget(find.byKey(const ValueKey('live-zone-name'))) as Text).data, 'No fresh heart rate');
    await h.shot('stale-hr');

    // The Display menu: labeled toggles and the orientation control (the header only has the chevron and the menu).
    await h.tap(find.byKey(const ValueKey('live-menu')));
    await h.waitFor(find.byKey(const ValueKey('live-display-menu')), reason: 'Display menu', scroll: false);
    for (final label in ['Display', 'Big text', 'Sound cues', 'Keep screen awake', 'Orientation']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    await h.shot('display-menu');
    // Big-text mode.
    await h.tap(find.byKey(const ValueKey('live-menu-bigtext')));
    await h.settle(8);
    // The orientation is remembered (Auto, then Portrait again: the simulator stays upright).
    await h.tap(find.byKey(const ValueKey('live-orientation-auto')));
    await h.settle(6);
    expect(await tester.runAsync(() => h.db!.getSetting('cardio_live_orientation')), 'auto');
    await h.tap(find.byKey(const ValueKey('live-orientation-portrait')));
    await h.settle(6);
    expect(await tester.runAsync(() => h.db!.getSetting('cardio_live_orientation')), 'portrait');
    await tester.tapAt(const Offset(200, 60)); // the barrier closes the menu
    await h.settle(8);
    await h.shot('big-text');
    await h.tap(find.byKey(const ValueKey('live-menu')));
    await h.tap(find.byKey(const ValueKey('live-menu-bigtext')));
    await tester.tapAt(const Offset(200, 60));
    await h.settle(6);
    now = now.add(const Duration(seconds: 2));
    hr(146);
    await tickSeconds();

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

    // Skip: the rest of the step is skipped and the next one starts.
    final before = (tester.widget(find.byKey(const ValueKey('live-step-name'))) as Text).data;
    await h.tap(find.byKey(const ValueKey('live-skip')));
    await h.settle(8);
    expect((tester.widget(find.byKey(const ValueKey('live-step-name'))) as Text).data, isNot(before), reason: 'skip moves on to the next step');

    // The machine level is recorded for level learning.
    await h.tap(find.byKey(const ValueKey('live-level-plus')));
    expect((tester.widget(find.byKey(const ValueKey('live-level'))) as Text).data, 'Level 6');

    // End: full-width stacked buttons with complete labels; Keep going returns to the session.
    await h.tap(find.byKey(const ValueKey('live-finish')));
    await h.waitFor(find.text('End this session?'), reason: 'End dialog', scroll: false);
    for (final label in ['End and rate', 'Keep going', 'Discard session']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.byKey(const ValueKey('live-end-confirm')), findsOneWidget);
    await h.shot('end-dialog');
    await h.tap(find.byKey(const ValueKey('live-keep-going')));
    await h.settle(6);
    expect(find.text('End this session?'), findsNothing);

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
