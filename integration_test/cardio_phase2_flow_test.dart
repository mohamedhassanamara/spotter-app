import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/ui/ui.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_plan_repository.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';

import 'harness.dart';

FakeCardioHealthSource _detrained({bool profile = true}) => FakeCardioHealthSource(
      profileValue: profile ? CardioProfile(dateOfBirth: DateTime(DateTime.now().year - 25, 1, 1), sex: BiologicalSex.male) : const CardioProfile(),
      vo2: 33,
      rhr: 78,
    );

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> next(AppHarness h) => h.tap(find.byKey(const ValueKey('q-next')));

  testWidgets('Questionnaire → plan: a 5K plan for a detrained user, why on every session', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh(overrides: [cardioHealthSourceProvider.overrideWithValue(_detrained())]);
    await h.onboard();
    await h.waitFor(find.byKey(const ValueKey('home-cardio')), reason: 'cardio card on Home');
    await h.tap(find.byKey(const ValueKey('home-cardio')));
    await h.waitFor(find.byKey(const ValueKey('cardio-setup')), reason: 'Cardio tab without a plan');
    await h.tap(find.byKey(const ValueKey('cardio-setup')));

    // 1 goal
    expect(tester.widget<SButton>(find.byKey(const ValueKey('q-next'))).onPressed, isNull, reason: 'a goal is required');
    await h.tap(find.byKey(const ValueKey('q-goal-distance')));
    await h.tap(find.byKey(const ValueKey('q-race-r5k')));
    await h.shot('cardio-questionnaire');
    await next(h);
    // 2 ability (age and sex are known from Health, so they are not asked)
    expect(find.byKey(const ValueKey('q-age')), findsNothing);
    await h.tap(find.byKey(const ValueKey('q-run-none')));
    await h.tap(find.byKey(const ValueKey('q-recency-overSix')));
    await h.tap(find.byKey(const ValueKey('q-smoking-quitRecently')));
    await next(h);
    // 3 screening: a "yes" shows the recommendation but never blocks
    await h.tap(find.byKey(const ValueKey('q-dizzy')));
    expect(find.byKey(const ValueKey('q-clearance')), findsOneWidget);
    await h.tap(find.byKey(const ValueKey('q-dizzy')));
    expect(find.byKey(const ValueKey('q-clearance')), findsNothing);
    await next(h);
    // 4 schedule: the days are the sessions (no separate number)
    expect(tester.widget<SButton>(find.byKey(const ValueKey('q-next'))).onPressed, isNull, reason: 'pick at least two days');
    await h.tap(find.byKey(const ValueKey('q-day-1')));
    await h.tap(find.byKey(const ValueKey('q-day-3')));
    await h.tap(find.byKey(const ValueKey('q-day-5')));
    expect((tester.widget(find.byKey(const ValueKey('q-sessions-value'))) as Text).data, '3 sessions a week');
    await next(h);
    // 5 equipment: only a bike → a distance goal cannot be coached
    await h.tap(find.byKey(const ValueKey('q-eq-outdoorRun')));
    await h.tap(find.byKey(const ValueKey('q-eq-bike')));
    expect(find.byKey(const ValueKey('q-eq-warning')), findsOneWidget);
    expect(tester.widget<SButton>(find.byKey(const ValueKey('q-next'))).onPressed, isNull);
    await h.tap(find.byKey(const ValueKey('q-eq-outdoorRun')));
    await next(h);
    // 6 review
    await h.waitFor(find.byKey(const ValueKey('q-level')), reason: 'review');
    expect(find.text('Starting level 1 of 10'), findsOneWidget);
    await h.shot('cardio-review');
    await h.tap(find.byKey(const ValueKey('q-create')));

    // Ends inside the Cardio tab (not a dead end); the one-time explainer opens first.
    await h.waitFor(find.byKey(const ValueKey('guide-pages')), reason: 'one-time explainer');
    await h.shot('cardio-guide');
    for (var i = 0; i < 3; i++) {
      await h.tap(find.byKey(const ValueKey('guide-next')));
    }
    await h.waitFor(find.byKey(const ValueKey('cardio-today')), reason: 'Cardio tab');
    await h.waitFor(find.byKey(const ValueKey('cardio-myplan')), reason: 'My plan card (further down the tab)');
    expect(find.byKey(const ValueKey('tab-home')), findsOneWidget, reason: 'all tabs reachable');
    await h.shot('cardio-tab');
    await h.tap(find.byKey(const ValueKey('cardio-full-plan')));
    await h.waitFor(find.byKey(const ValueKey('plan-title')), reason: 'plan screen');
    expect(find.textContaining('5K plan'), findsOneWidget);
    expect(find.byKey(const ValueKey('plan-phases')), findsOneWidget);
    await h.waitFor(find.byKey(const ValueKey('plan-session-1-0')), reason: 'first session');
    await h.shot('cardio-plan');
    await h.tap(find.byKey(const ValueKey('plan-session-1-0')));
    expect(find.byKey(const ValueKey('plan-session-1-0-why')), findsOneWidget);
    expect((tester.widget(find.byKey(const ValueKey('plan-session-1-0-why'))) as Text).data, contains('Walk-run'));
    // Normal back behaviour: plan → Cardio tab → Home tab.
    await tester.pageBack();
    await h.settle();
    await h.scrollToTop();
    await h.waitFor(find.byKey(const ValueKey('cardio-today')), reason: 'back to the Cardio tab');
    await h.tap(find.byKey(const ValueKey('tab-home')));
    await h.waitFor(find.byKey(const ValueKey('home-cardio')), reason: 'Home reachable');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });

  testWidgets('Unrealistic date: explains and offers a realistic date; editing later asks before regenerating', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh(overrides: [cardioHealthSourceProvider.overrideWithValue(_detrained(profile: false))]);
    await h.onboard();
    await h.tap(find.byKey(const ValueKey('home-cardio')));
    await h.tap(find.byKey(const ValueKey('cardio-setup')));
    await h.tap(find.byKey(const ValueKey('q-goal-distance')));
    await h.tap(find.byKey(const ValueKey('q-race-r10k')));
    // Target date: 5 weeks away.
    await h.tap(find.byKey(const ValueKey('q-target-date')));
    await h.tap(find.text('OK'));
    await next(h);
    // Health has no age/sex: asked here.
    await tester.enterText(find.byKey(const ValueKey('q-age')), '25');
    await h.tap(find.byKey(const ValueKey('q-sex-male')));
    await h.tap(find.byKey(const ValueKey('q-run-none')));
    await next(h);
    await next(h);
    for (final d in [1, 3, 5]) {
      await h.tap(find.byKey(ValueKey('q-day-$d')));
    }
    await next(h);
    await next(h);
    await h.waitFor(find.byKey(const ValueKey('q-feasibility')), reason: 'feasibility card');
    expect(find.text('That date is too soon'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('q-create'))).onPressed, isNull, reason: 'pick a realistic option first');
    await h.shot('cardio-feasibility');
    await h.tap(find.byKey(const ValueKey('q-use-proposed')));
    expect(find.text('Your date works'), findsOneWidget);
    await h.tap(find.byKey(const ValueKey('q-create')));
    await h.waitFor(find.byKey(const ValueKey('guide-pages')), reason: 'explainer');
    await h.tap(find.byKey(const ValueKey('guide-close')));
    await h.waitFor(find.byKey(const ValueKey('cardio-myplan')), reason: 'Cardio tab');
    expect(find.textContaining('10K'), findsWidgets);

    // Edit: regenerating asks for confirmation; cancelling keeps the plan.
    await h.tap(find.byKey(const ValueKey('cardio-edit')));
    for (var i = 0; i < 5; i++) {
      await next(h);
    }
    await h.waitFor(find.byKey(const ValueKey('q-create')), reason: 'review again');
    await h.tap(find.byKey(const ValueKey('q-create')));
    await h.waitFor(find.text('Regenerate your plan?'), reason: 'confirmation');
    await h.tap(find.text('Cancel'));
    expect(find.byKey(const ValueKey('q-create')), findsOneWidget, reason: 'still on the review');
    final spec = await tester.runAsync(() => h.db!.getSetting(CardioPlanSpec.kLevel));
    expect(spec, isNotNull);
    await h.tap(find.byKey(const ValueKey('q-create')));
    await h.tap(find.byKey(const ValueKey('q-confirm-regenerate')));
    await h.waitFor(find.byKey(const ValueKey('cardio-myplan')), reason: 'Cardio tab after regenerate');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
