import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_plan_repository.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/data/cardio_session_repository.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/max_hr.dart';
import 'package:spotter/features/cardio/domain/plan_generator.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/domain/session_results.dart';
import 'package:spotter/features/cardio/domain/starting_level.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';
import 'package:spotter/router.dart';

import 'harness.dart';

/// A plan with a session today, and that session finished (78 % of its time in the easy zone, 40 minutes).
Future<({int id, PlannedSession session})> _seed(AppHarness h, WidgetTester tester) async {
  final now = DateTime.now();
  final q = Questionnaire(
    healthGoals: const {HealthGoal.generalHealth},
    runAbility: RunAbility.fiveTo15,
    sessionsPerWeek: 3,
    preferredWeekdays: {now.weekday, (now.weekday + 1) % 7 + 1, (now.weekday + 3) % 7 + 1},
    equipment: const Equipment(outdoor: false, bike: true, elliptical: true),
  );
  final today = DateTime(now.year, now.month, now.day);
  final plan = generatePlan(PlanInput(questionnaire: q, level: 5, start: today));
  final session = plan.weeks.first.sessions.firstWhere((s) => s.dayOffset == 0);
  late int id;
  await tester.runAsync(() async {
    await h.db!.putSetting(CardioPlanSpec.kQuestionnaire, q.encode());
    await h.db!.putSetting(CardioPlanSpec.kLevel, '5');
    await h.db!.putSetting(CardioPlanSpec.kStart, today.toIso8601String());
    await h.db!.putSetting('cardio_guide_seen', 'true');
    final repo = CardioSessionRepository(h.db!);
    final at = DateTime(now.year, now.month, now.day, 6, 30);
    id = await repo.start(planned: session, at: at);
    await repo.finish(
      id,
      end: at.add(const Duration(minutes: 40)),
      result: SessionResult(completionPct: 100, timeInZonePct: 78, aboveZonePct: 6, avgHr: 145, maxHr: 158, hrDriftPct: 2.1, hrRecovery1m: 25, load: session.load, zoneSeconds: const {1: 600, 2: 1800}),
    );
  });
  return (id: id, session: session);
}

FakeCardioHealthSource _fake() {
  final now = DateTime.now();
  return FakeCardioHealthSource(
    profileValue: CardioProfile(dateOfBirth: DateTime(now.year - 30, 1, 1), sex: BiologicalSex.male),
    vo2: 45,
    rhr: 60,
    hrSource: (from, to) => [for (var t = from; t.isBefore(to); t = t.add(const Duration(seconds: 10))) HrSample(t, 145 + 8 * math.sin(t.difference(from).inSeconds / 90))],
  );
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('After a cardio session: calculating → complete (rings, graph, counts) → emoji rating → Engine → streak → Home', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh(overrides: [cardioHealthSourceProvider.overrideWithValue(_fake())]);
    await h.onboard();
    final seeded = await _seed(h, tester);

    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(Routes.cardioResult(seeded.id));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('calculating-results')), findsOneWidget, reason: '"Calculating your results…" first, as for lifting');
    await h.shot('01-calculating');

    // Session complete: the check draws, then the summary animates in.
    await h.waitFor(find.byKey(const ValueKey('complete-title')), reason: 'complete', scroll: false);
    expect(find.byKey(const ValueKey('after-continue')), findsNothing, reason: 'Continue appears when the show is over');
    await tester.pump(const Duration(milliseconds: 500));
    await h.shot('02-check-drawing');
    await tester.pump(const Duration(milliseconds: 700));
    final early = int.parse((tester.widget(find.byKey(const ValueKey('complete-pct'))) as Text).data!.replaceAll('%', ''));
    expect(early, lessThan(78), reason: 'the ring is still filling and the % counting up');
    await h.shot('03-ring-and-graph-filling');
    await h.waitFor(find.byKey(const ValueKey('after-continue')), reason: 'show over', scroll: false, timeout: const Duration(seconds: 15));
    expect((tester.widget(find.byKey(const ValueKey('complete-pct'))) as Text).data, '78%');
    expect((tester.widget(find.byKey(const ValueKey('complete-ring-label'))) as Text).data, contains('78% in your'));
    expect((tester.widget(find.byKey(const ValueKey('complete-ring-label'))) as Text).data, contains('zone'));
    expect((tester.widget(find.byKey(const ValueKey('complete-duration'))) as Text).data, '40 min');
    expect((tester.widget(find.byKey(const ValueKey('complete-avg'))) as Text).data, '145 bpm');
    expect((tester.widget(find.byKey(const ValueKey('complete-xp'))) as Text).data, startsWith('+'));
    expect(find.byKey(const ValueKey('complete-graph')), findsOneWidget);
    await h.shot('04-complete-final');
    await h.tap(find.byKey(const ValueKey('after-continue')));

    // Rating: four emoji, each with its word; the choice decides the adaptation.
    await h.waitFor(find.byKey(const ValueKey('rating-title')), reason: 'rating', scroll: false);
    for (final (n, e, l) in [('easy', '😌', 'Easy'), ('justRight', '🙂', 'Just right'), ('hard', '😮‍💨', 'Hard'), ('couldntFinish', '😵', 'Couldn\'t finish')]) {
      expect((tester.widget(find.byKey(ValueKey('rate-emoji-$n'))) as Text).data, e);
      expect((tester.widget(find.byKey(ValueKey('rate-label-$n'))) as Text).data, l);
    }
    expect(find.byKey(const ValueKey('after-continue')), findsNothing, reason: 'Continue needs a rating; Skip leaves the plan as it is');
    await h.shot('05-rating');
    await tester.tap(find.byKey(const ValueKey('rate-hard')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    await h.shot('06-rating-bounce');
    await h.waitFor(find.byKey(const ValueKey('result-adaptation')), reason: 'what happens next', scroll: false);
    expect((tester.widget(find.byKey(const ValueKey('result-action'))) as Text).data, startsWith('Repeat'));
    await h.shot('07-rating-adaptation');
    await h.tap(find.byKey(const ValueKey('after-continue')));

    // Engine: the heat gauge fills.
    await h.waitFor(find.byKey(const ValueKey('engine-step-orb')), reason: 'Engine', scroll: false);
    await tester.pump(const Duration(milliseconds: 600));
    await h.shot('08-engine-gauge-filling');
    await h.waitFor(find.byKey(const ValueKey('after-continue')), reason: 'gauge done', scroll: false, timeout: const Duration(seconds: 15));
    expect((tester.widget(find.byKey(const ValueKey('engine-step-label'))) as Text).data, contains('° / 100°'));
    await h.shot('09-engine-final');
    await h.tap(find.byKey(const ValueKey('after-continue')));

    // Streak: the first cardio day grows it (calendar stamp + fire), then Home.
    await h.waitFor(find.text('STREAK'), reason: 'streak screen', scroll: false);
    await h.shot('10-streak');
    await h.waitFor(find.byKey(const ValueKey('after-continue')), reason: 'streak show over', scroll: false, timeout: const Duration(seconds: 20));
    await h.tap(find.byKey(const ValueKey('after-continue')));
    await h.waitFor(find.byKey(const ValueKey('home-cardio')), reason: 'Home', scroll: false);

    // The chosen emoji is on the session in the Cardio tab's recent list, the plan and the session details.
    final stored = (await tester.runAsync(() => h.db!.select(h.db!.cardioSessions).get()))!.single;
    expect(stored.rating, 'hard');
    await h.tap(find.byIcon(Icons.local_fire_department_outlined));
    await h.waitFor(find.byKey(ValueKey('cardio-recent-emoji-${seeded.id}')), reason: 'recent sessions');
    expect((tester.widget(find.byKey(ValueKey('cardio-recent-emoji-${seeded.id}'))) as Text).data, '😮‍💨');
    await h.tap(find.byKey(ValueKey('cardio-recent-${seeded.id}')));
    await h.waitFor(find.byKey(const ValueKey('details-emoji')), reason: 'session details', scroll: false);
    expect((tester.widget(find.byKey(const ValueKey('details-emoji'))) as Text).data, '😮‍💨');
    expect((tester.widget(find.byKey(const ValueKey('details-rating'))) as Text).data, 'Hard');
    await h.shot('11-session-details');
    await tester.pageBack();
    await h.settle();
    await h.scrollToTop();
    await h.tap(find.byKey(const ValueKey('cardio-full-plan')));
    await h.waitFor(find.byKey(ValueKey('plan-rating-${seeded.session.key}')), reason: 'emoji on the session in the plan');
    expect((tester.widget(find.byKey(ValueKey('plan-rating-${seeded.session.key}'))) as Text).data, '😮‍💨');
    await h.shot('12-plan-history-emoji');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });

  testWidgets('Skip goes straight Home and leaves the plan unchanged; Reduce Motion shows every animation finished', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh(overrides: [cardioHealthSourceProvider.overrideWithValue(_fake())]);
    await h.onboard();
    final seeded = await _seed(h, tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(Routes.cardioResult(seeded.id));
    await h.waitFor(find.byKey(const ValueKey('complete-title')), reason: 'complete', scroll: false);
    await h.settle(4);
    // Static versions: nothing is mid-animation, Continue is there at once and the numbers are final.
    expect(find.byKey(const ValueKey('after-continue')), findsOneWidget);
    expect((tester.widget(find.byKey(const ValueKey('complete-pct'))) as Text).data, '78%');
    await h.shot('13-reduce-motion-complete');
    await h.tap(find.byKey(const ValueKey('after-continue')));
    await h.waitFor(find.byKey(const ValueKey('rating-title')), reason: 'rating', scroll: false);
    await h.tap(find.byKey(const ValueKey('after-skip')));
    await h.waitFor(find.byKey(const ValueKey('home-cardio')), reason: 'Home after Skip', scroll: false);
    final rows = (await tester.runAsync(() => h.db!.select(h.db!.cardioSessions).get()))!;
    expect(rows.single.rating, isNull, reason: 'no rating: the plan stays as it is');
    // XP was still settled while the results were calculated.
    final xp = (await tester.runAsync(() => h.db!.select(h.db!.xpEvents).get()))!;
    expect(xp.where((e) => e.reason == 'cardio').length, 1);
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
