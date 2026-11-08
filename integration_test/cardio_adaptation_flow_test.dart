import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_plan_repository.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/data/cardio_session_repository.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/plan_generator.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/domain/session_results.dart';
import 'package:spotter/features/cardio/domain/starting_level.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';
import 'package:spotter/core/ui/ui.dart';
import 'package:spotter/router.dart';

import 'harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  FakeCardioHealthSource fake() => FakeCardioHealthSource(
        profileValue: CardioProfile(dateOfBirth: DateTime(DateTime.now().year - 30, 1, 1), sex: BiologicalSex.male),
        vo2: 45,
        rhr: 60,
      );

  testWidgets('Weekly re-plan: two easy sessions in a row move the plan up, with "what changed and why"', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh(overrides: [cardioHealthSourceProvider.overrideWithValue(fake())]);
    await h.onboard();
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day).subtract(const Duration(days: 8)); // week 2 of the plan
    const q = Questionnaire(raceGoal: RaceGoal.r5k, runAbility: RunAbility.none, sessionsPerWeek: 3, equipment: Equipment(outdoor: true, treadmill: true));
    final plan = generatePlan(PlanInput(questionnaire: q, level: 1, start: start));
    await tester.runAsync(() async {
      await h.db!.putSetting(CardioPlanSpec.kQuestionnaire, q.encode());
      await h.db!.putSetting(CardioPlanSpec.kLevel, '1');
      await h.db!.putSetting(CardioPlanSpec.kStart, start.toIso8601String());
      await h.db!.putSetting('cardio_guide_seen', 'true');
      final repo = CardioSessionRepository(h.db!);
      for (final s in plan.weeks.first.sessions) {
        final at = plan.dateOf(s).add(const Duration(hours: 8));
        final id = await repo.start(planned: s, at: at);
        await repo.finish(
          id,
          end: at.add(Duration(seconds: s.seconds)),
          result: SessionResult(completionPct: 100, timeInZonePct: 88, aboveZonePct: 4, avgHr: 140, maxHr: 150, hrDriftPct: null, hrRecovery1m: null, load: s.load, zoneSeconds: const {}),
          rating: SessionRating.easy,
        );
      }
    });

    await h.tap(find.byKey(const ValueKey('tab-cardio')));
    await h.waitFor(find.byKey(const ValueKey('cardio-what-changed')), reason: 'what changed this week');
    final texts = find.byKey(const ValueKey('cardio-what-changed')).evaluate().map((e) => (e.widget as Text).data!).join(' | ');
    expect(texts, contains('Two easy sessions'), reason: 'the reason, in plain words');
    final stored = (await tester.runAsync(() => h.db!.getSetting(CardioPlanSpec.kReplans)))!;
    expect(stored, contains('"w":2'));
    await h.shot('cardio-what-changed');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });

  testWidgets('Goal event: its own celebration, then the next goal is offered', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh(overrides: [cardioHealthSourceProvider.overrideWithValue(fake())]);
    await h.onboard();
    final today = DateTime.now();
    const q = Questionnaire(raceGoal: RaceGoal.r5k, runAbility: RunAbility.thirtyPlus, sessionsPerWeek: 3, equipment: Equipment(outdoor: true, treadmill: true));
    final plan = generatePlan(PlanInput(questionnaire: q, level: 9, start: DateTime(today.year, today.month, today.day)));
    final event = plan.weeks.last.sessions.last;
    expect(event.isGoalEvent, isTrue);
    late int id;
    await tester.runAsync(() async {
      await h.db!.putSetting(CardioPlanSpec.kQuestionnaire, q.encode());
      await h.db!.putSetting(CardioPlanSpec.kLevel, '9');
      await h.db!.putSetting(CardioPlanSpec.kStart, DateTime(today.year, today.month, today.day).toIso8601String());
      await h.db!.putSetting('cardio_guide_seen', 'true');
      final repo = CardioSessionRepository(h.db!);
      final at = DateTime(today.year, today.month, today.day, 9);
      id = await repo.start(planned: event, at: at);
      await repo.finish(
        id,
        end: at.add(const Duration(minutes: 31, seconds: 20)),
        result: const SessionResult(completionPct: 100, timeInZonePct: null, aboveZonePct: null, avgHr: 162, maxHr: 178, hrDriftPct: null, hrRecovery1m: 28, load: 90, zoneSeconds: {}),
      );
    });

    final ctx = tester.element(find.byType(Scaffold).first);
    GoRouter.of(ctx).go(Routes.cardioResult(id));
    // Complete → rating → Engine → the goal celebration.
    await h.waitFor(find.byKey(const ValueKey('after-continue')), reason: 'complete', scroll: false, timeout: const Duration(seconds: 20));
    await h.tap(find.byKey(const ValueKey('after-continue')));
    await h.tap(find.byKey(const ValueKey('rate-justRight')));
    await h.waitFor(find.byKey(const ValueKey('after-continue')), reason: 'continue after rating', scroll: false);
    await h.tap(find.byKey(const ValueKey('after-continue')));
    for (var i = 0; i < 3 && find.byKey(const ValueKey('goal-celebration')).evaluate().isEmpty; i++) {
      await h.waitFor(find.byKey(const ValueKey('after-continue')), reason: 'continue to the goal', scroll: false, timeout: const Duration(seconds: 20));
      await h.tap(find.byKey(const ValueKey('after-continue')));
      await h.settle(4);
    }
    await h.waitFor(find.byKey(const ValueKey('goal-celebration')), reason: 'goal celebration', scroll: false);
    expect((tester.widget(find.byKey(const ValueKey('goal-title'))) as Text).data, '5K complete');
    expect((tester.widget(find.byKey(const ValueKey('goal-time'))) as Text).data, '31:20');
    expect((tester.widget(find.byKey(const ValueKey('goal-hr'))) as Text).data, contains('162'));
    expect(find.byKey(const ValueKey('goal-achievement')), findsOneWidget);
    await h.shot('cardio-goal-complete');
    for (var i = 0; i < 2; i++) {
      await h.tap(find.byKey(const ValueKey('after-continue')));
      await h.settle(6);
      if (find.byKey(const ValueKey('home-cardio')).evaluate().isNotEmpty) break;
      await h.waitFor(find.byKey(const ValueKey('after-continue')), reason: 'continue', scroll: false, timeout: const Duration(seconds: 20));
    }
    await h.waitFor(find.byKey(const ValueKey('home-cardio')), reason: 'Home', scroll: false);
    await h.tap(find.byKey(const ValueKey('tab-cardio')));
    await h.waitFor(find.byKey(const ValueKey('cardio-goal-done')), reason: 'goal complete on the Cardio tab');
    await h.tap(find.byKey(const ValueKey('cardio-next-goal')));
    await h.waitFor(find.byKey(const ValueKey('q-race-r10k')), reason: 'questionnaire');
    expect(tester.widget<SOptionRow>(find.byKey(const ValueKey('q-race-r10k'))).selected, isTrue, reason: 'the next distance is preselected');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
