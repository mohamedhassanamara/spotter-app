import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/features/cardio/data/cardio_engine_providers.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/data/cardio_session_repository.dart';
import 'package:spotter/features/cardio/domain/cardio_rewards.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/session_results.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';
import 'package:spotter/router.dart';

import 'harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Engine: the Cardio screen, history chart, rank-up moment, XP, achievements, streak and the Profile card', (tester) async {
    final h = AppHarness(tester);
    final now = DateTime.now();
    final fake = FakeCardioHealthSource(
      profileValue: CardioProfile(dateOfBirth: DateTime(now.year - 30, 1, 1), sex: BiologicalSex.male),
      vo2: 50, // ~84th percentile for a 30-year-old man → Inferno (the fake adds ±0.4 by day, so stay clear of a band edge)
      rhr: 54,
    );
    await h.launchFresh(overrides: [cardioHealthSourceProvider.overrideWithValue(fake)]);
    await h.onboard();

    // A finished 30-minute run, and the last Engine the user was shown: Ember.
    late int id;
    await tester.runAsync(() async {
      final planned = PlannedSession(
        week: 1, dayOffset: 0, weekday: now.weekday, type: SessionType.easy, modality: CardioModality.treadmill, why: 'x',
        blocks: const [
          StepBlock([SessionStep(StepKind.warmup, 300, 1, 'easy warm-up')]),
          StepBlock([SessionStep(StepKind.steady, 1800, 2, 'steady')]),
          StepBlock([SessionStep(StepKind.cooldown, 300, 1, 'easy cool-down')]),
        ],
      );
      final repo = CardioSessionRepository(h.db!);
      final at = DateTime(now.year, now.month, now.day, 6, 30);
      id = await repo.start(planned: planned, at: at);
      await repo.finish(id, end: at.add(const Duration(minutes: 40)), result: const SessionResult(completionPct: 100, timeInZonePct: 92, aboveZonePct: 2, avgHr: 145, maxHr: 156, hrDriftPct: 2, hrRecovery1m: 26, load: 70, zoneSeconds: {1: 600, 2: 1800}));
      await h.db!.putSetting('engine_seen_position', '7.0'); // Ember I
    });

    // Cardio tab: the Engine card shows the current form.
    await h.tap(find.byIcon(Icons.local_fire_department_outlined));
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    await h.settle(10);
    final rank = container.read(engineRankProvider)!;
    expect(rank.name, startsWith('Inferno'));

    // The after-session flow settles the session: loader → complete (XP, achievements) → rating → Engine (heat gauge, then the rank-up moment).
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(Routes.cardioResult(id));
    await h.waitFor(find.byKey(const ValueKey('after-continue')), reason: 'complete show over', scroll: false, timeout: const Duration(seconds: 20));
    expect((tester.widget(find.byKey(const ValueKey('complete-xp'))) as Text).data, '+${cardioXp({1: 10, 2: 30})}');
    expect(find.byKey(const ValueKey('result-ach-run_30')), findsOneWidget, reason: 'first 30 min continuous run');
    expect(find.byKey(const ValueKey('result-ach-zone2_5')), findsNothing);
    await h.tap(find.byKey(const ValueKey('after-continue')));
    await h.tap(find.byKey(const ValueKey('rate-justRight')));
    await h.waitFor(find.byKey(const ValueKey('after-continue')), reason: 'continue after rating', scroll: false);
    await h.tap(find.byKey(const ValueKey('after-continue')));
    await h.waitFor(find.byKey(const ValueKey('engine-step-orb')), reason: 'Engine step', scroll: false);
    await h.waitFor(find.byKey(const ValueKey('engine-rankup')), reason: 'rank-up moment after the gauge fills', scroll: false, timeout: const Duration(seconds: 15));
    await tester.pump(const Duration(milliseconds: 300));
    await h.shot('engine-rankup-1-collapse');
    await tester.pump(const Duration(milliseconds: 700));
    await h.shot('engine-rankup-2-collapsing');
    await tester.pump(const Duration(milliseconds: 600));
    await h.shot('engine-rankup-3-stillness');
    await tester.pump(const Duration(milliseconds: 500));
    await h.shot('engine-rankup-4-burst');
    await tester.pump(const Duration(milliseconds: 1500));
    await h.shot('engine-rankup-5-name');
    await tester.pump(const Duration(milliseconds: 1500));
    expect((tester.widget(find.byKey(const ValueKey('rankup-name'))) as Text).data, rank.name);
    await h.tap(find.byKey(const ValueKey('rankup-continue')));

    // Rewarded once: the XP is in the totals. Cardio counts for the streak.
    final xp1 = (await tester.runAsync(() => h.db!.select(h.db!.xpEvents).get()))!;
    expect(xp1.where((e) => e.reason == 'cardio').length, 1);
    expect(container.read(dayStreakProvider)!.days, greaterThanOrEqualTo(1));
    for (var i = 0; i < 3; i++) {
      await h.waitFor(find.byKey(const ValueKey('after-continue')), reason: 'continue', scroll: false, timeout: const Duration(seconds: 20));
      await h.tap(find.byKey(const ValueKey('after-continue')));
      await h.settle(6);
      if (find.byKey(const ValueKey('home-cardio')).evaluate().isNotEmpty) break;
    }
    await h.waitFor(find.byKey(const ValueKey('home-cardio')), reason: 'Home', scroll: false);
    await h.tap(find.byIcon(Icons.local_fire_department_outlined));

    // The Engine screen.
    await h.scrollToTop();
    await h.waitFor(find.byKey(const ValueKey('cardio-engine')), reason: 'engine card', scroll: false);
    await h.tap(find.byKey(const ValueKey('cardio-engine')));
    await h.waitFor(find.byKey(const ValueKey('engine-label')), reason: 'engine screen', scroll: false);
    expect((tester.widget(find.byKey(const ValueKey('engine-label'))) as Text).data, contains('Inferno'));
    expect((tester.widget(find.byKey(const ValueKey('engine-label'))) as Text).data, contains('° / 100°'));
    expect(find.byKey(const ValueKey('engine-peak')), findsOneWidget);
    await h.shot('engine-screen');
    await h.waitFor(find.byKey(const ValueKey('stat-vo2')), reason: 'stat cards');
    expect(find.byKey(const ValueKey('stat-rhr')), findsOneWidget);
    expect(find.byKey(const ValueKey('stat-z2')), findsOneWidget);
    expect(find.byKey(const ValueKey('stat-efficiency')), findsOneWidget);
    await h.waitFor(find.byKey(const ValueKey('engine-history')), reason: 'history chart');
    await h.waitFor(find.byKey(const ValueKey('engine-plot')), reason: 'chart plot');
    await h.tap(find.byKey(const ValueKey('engine-range-month')));
    await h.tap(find.byKey(const ValueKey('engine-range-all')));
    await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('engine-plot'))));
    await h.settle(6);
    expect(find.byKey(const ValueKey('engine-tooltip')), findsOneWidget, reason: 'tap a point to inspect it');
    await h.shot('engine-chart-tooltip');
    await h.waitFor(find.byKey(const ValueKey('engine-ladder')), reason: 'ladder of forms');
    for (final t in ['spark', 'ember', 'flame', 'blaze', 'inferno', 'nova', 'supernova']) {
      expect(find.byKey(ValueKey('ladder-$t')), findsOneWidget, reason: t);
    }
    await tester.pageBack();
    await h.settle();

    // Profile: the Strength badge and the Engine orb side by side.
    await h.tap(find.byIcon(Icons.person_outline_rounded));
    await h.waitFor(find.byKey(const ValueKey('profile-strength-engine')), reason: 'profile card');
    expect((tester.widget(find.byKey(const ValueKey('profile-engine-name'))) as Text).data, startsWith('Inferno'));
    expect(find.byKey(const ValueKey('hybrid-title')), findsNothing, reason: 'strength is not Platinum yet');
    await h.shot('profile-strength-engine');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
