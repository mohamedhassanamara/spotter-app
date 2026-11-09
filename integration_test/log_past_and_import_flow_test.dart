import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/workout/data/routine_repository.dart';

import 'harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Log a past workout for today, link the Watch workout from Health, then streak, history and ranks follow', (tester) async {
    final h = AppHarness(tester);
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day, 7);
    final hk = HealthWorkout(
      id: 'HK-STRENGTH-1',
      type: 'strength',
      label: 'Traditional Strength Training',
      kind: 'strength',
      start: start,
      end: start.add(const Duration(minutes: 52)),
      avgHr: 118,
      kcal: 310,
      source: 'com.apple.health.watch',
    );
    final fake = FakeCardioHealthSource(healthWorkouts: [hk]);
    await h.launchFresh(overrides: [cardioHealthSourceProvider.overrideWithValue(fake)]);
    await h.onboard();

    // A routine with one exercise to log against.
    await tester.runAsync(() async {
      final info = (await ExerciseRepository(h.db!).byId('Barbell_Bench_Press_-_Medium_Grip'))!;
      final routines = RoutineRepository(h.db!);
      final id = await routines.create('Push A');
      await routines.addExercise(id, info, const SettingsModel());
    });

    // Home offers the Health workout; Train → "Log a past workout" shows the same one on the screen.
    await h.waitFor(find.byKey(const ValueKey('home-health-workout')), reason: 'gentle card on Home', scroll: false);
    await h.shot('log-home-card');
    await h.tap(find.byKey(const ValueKey('tab-train')));
    await h.tap(find.byKey(const ValueKey('train-log-past')));
    await h.waitFor(find.byKey(const ValueKey('past-health-HK-STRENGTH-1')), reason: 'Found a Watch workout today', scroll: false);
    expect(find.textContaining('Found a Watch workout today: Traditional Strength Training, 52 min'), findsOneWidget);
    await h.tap(find.byKey(const ValueKey('past-use-health')));
    await h.shot('log-past-setup');

    // Pick the routine, continue, accept every set (prefilled with the suggestions), save.
    final routineChip = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('past-routine-') && (w.key! as ValueKey<String>).value != 'past-routine-empty');
    await h.tap(routineChip.first);
    await h.tap(find.byKey(const ValueKey('past-continue')));
    await h.waitFor(find.byKey(const ValueKey('past-accept-all')), reason: 'the entry grid', scroll: false);
    await h.shot('log-past-grid');
    await h.tap(find.byKey(const ValueKey('past-accept-all')));
    await h.tap(find.byKey(const ValueKey('past-save')));

    // Today: the usual after-workout sequence.
    await h.waitFor(find.byKey(const ValueKey('after-continue')), reason: 'after-workout flow', scroll: false, timeout: const Duration(seconds: 20));
    await h.shot('log-past-after');

    final sessions = (await tester.runAsync(() => h.db!.select(h.db!.sessions).get()))!;
    expect(sessions.length, 1);
    expect(sessions.single.source, 'logged');
    expect(sessions.single.status, 'finished');
    expect(sessions.single.startedAt, hk.start, reason: 'the linked Health workout set the time');
    expect(sessions.single.endedAt, hk.end);
    expect(sessions.single.healthSynced, isFalse, reason: 'Spotter wrote no second workout to Health');
    final links = await tester.runAsync(() => h.db!.getSetting('health_links'));
    expect(links, contains('HK-STRENGTH-1'));
    expect(links, contains('"id":${sessions.single.id}'));
    final xp = (await tester.runAsync(() => h.db!.select(h.db!.xpEvents).get()))!;
    expect(xp.where((e) => e.reason == 'session'), isNotEmpty);

    // The Health workout is no longer offered; the workout shows in History with its label.
    await h.tap(find.byKey(const ValueKey('after-skip')));
    await h.waitFor(find.byKey(const ValueKey('tab-home')), reason: 'back to the app', scroll: false, timeout: const Duration(seconds: 20));
    expect(find.byKey(const ValueKey('home-health-workout')), findsNothing, reason: 'the Health workout is linked now');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
