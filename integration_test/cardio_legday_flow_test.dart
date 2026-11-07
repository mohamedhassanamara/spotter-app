import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_plan_repository.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/domain/starting_level.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';

import 'harness.dart';

/// A health-goal plan with a session on today, the day after, and four days after.
Future<void> _seedPlan(AppHarness h, WidgetTester tester) async {
  final today = DateTime.now();
  final q = Questionnaire(
    healthGoals: const {HealthGoal.generalHealth},
    runAbility: RunAbility.fiveTo15,
    sessionsPerWeek: 3,
    preferredWeekdays: {today.weekday, (today.weekday + 1) % 7 + 1, (today.weekday + 3) % 7 + 1},
    equipment: const Equipment(outdoor: false, bike: true, elliptical: true),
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

  testWidgets('Leg days: the one-tap correction moves cardio and rebalances; settings show leg sets per routine', (tester) async {
    final h = AppHarness(tester);
    final fake = FakeCardioHealthSource(
      profileValue: CardioProfile(dateOfBirth: DateTime(DateTime.now().year - 30, 1, 1), sex: BiologicalSex.male),
      vo2: 45,
      rhr: 60,
    );
    await h.launchFresh(overrides: [cardioHealthSourceProvider.overrideWithValue(fake)]);
    await h.onboard();
    await _seedPlan(h, tester);

    await h.tap(find.byIcon(Icons.local_fire_department_outlined));
    await h.waitFor(find.byKey(const ValueKey('cardio-today')), reason: 'Cardio tab');
    await h.waitFor(find.byKey(const ValueKey('cardio-start')), reason: 'a session today');
    final before = (tester.widget(find.byKey(const ValueKey('cardio-today-title'))) as Text).data!;
    await h.shot('cardio-today');

    // "Doing legs today?" → today becomes a cardio rest day, the session moves.
    await h.tap(find.byKey(const ValueKey('cardio-doing-legs')));
    await h.scrollToTop();
    await h.waitFor(find.text('Rest day: Legs is likely today'), reason: 'leg day today', scroll: false);
    expect(find.byKey(const ValueKey('cardio-start')), findsNothing);
    expect(find.byKey(const ValueKey('cardio-not-legs')), findsOneWidget);
    await h.waitFor(find.byKey(const ValueKey('cardio-plan-updated')), reason: 'plan updated note');
    expect(find.textContaining('Plan updated'), findsOneWidget);
    await h.shot('cardio-legday-moved');

    // "Not doing legs today?" frees the day again.
    await h.scrollToTop();
    await h.tap(find.byKey(const ValueKey('cardio-not-legs')));
    await h.scrollToTop();
    await h.waitFor(find.byKey(const ValueKey('cardio-start')), reason: 'the session is back today', scroll: false);
    expect((tester.widget(find.byKey(const ValueKey('cardio-today-title'))) as Text).data, before);

    // Settings: weighted leg sets per routine, an editable threshold.
    await h.tap(find.byIcon(Icons.home_outlined));
    await h.tap(find.byIcon(Icons.settings_outlined).first);
    await h.waitFor(find.byKey(const ValueKey('leg-threshold-value')), reason: 'leg days card');
    expect((tester.widget(find.byKey(const ValueKey('leg-threshold-value'))) as Text).data, '8');
    final rows = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('leg-row-'));
    expect(rows, findsWidgets);
    expect(find.textContaining(RegExp(r'leg sets ≥ 8')), findsWidgets, reason: 'at least one routine is a leg day');
    expect(find.textContaining(RegExp(r'leg sets < 8')), findsWidgets, reason: 'and others are not');
    await h.shot('cardio-leg-days-settings');
    await h.tap(find.byKey(const ValueKey('leg-threshold-plus')));
    expect((tester.widget(find.byKey(const ValueKey('leg-threshold-value'))) as Text).data, '9');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
