import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/readiness/domain/metrics_aggregator.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_plan.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/domain/engine_rank.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';

import '../shots/app_driver.dart';
import '../support/demo_data.dart';
import '../support/fake_cardio.dart';

/// Getting around cardio and the two ladders: a plan with every goal, made on a Sunday when none of its days is left.
void main() {
  final sunday = DateTime(2026, 12, 27, 18, 21);
  Finder key(String k) => find.byKey(ValueKey(k));
  final q = Questionnaire(healthGoals: HealthGoal.values.toSet(), preferredWeekdays: const {1, 2, 4, 6}, equipment: const Equipment(treadmill: true), age: 29, sex: BiologicalSex.male);

  Future<AppDriver> open(WidgetTester t, {String phone = '17pro', double text = 1, DateTime? at, bool old = false}) => AppDriver.open(t, 'around-$phone-$text', phone: phone, text: text, at: at ?? sunday, overrides: [
        cardioHealthSourceProvider.overrideWithValue(FakeCardioHealthSource(vo2: 36.6, vo2Samples: [TimedValue(sunday.subtract(const Duration(days: 2)), sunday.subtract(const Duration(days: 2)), 36.6)], rhr: 68, profileValue: CardioProfile(dateOfBirth: DateTime(1997, 5, 4), sex: BiologicalSex.male))),
      ], seed: (db, now) async {
        await fillDemo(db, at: now);
        final spec = await CardioPlanController(db).create(q, level: 3, now: sunday);
        if (old) await db.putSetting(CardioPlanSpec.setting, CardioPlanSpec(id: spec.id, questionnaire: q, level: 3, created: spec.created).encode());
        await db.delete(db.importedSessions).go();
        for (var i = 1; i <= 5; i++) {
          final s = now.subtract(Duration(days: i * 2));
          await db.into(db.importedSessions).insert(ImportedSessionsCompanion.insert(
              healthWorkoutId: 'a$i', activityType: i.isEven ? 'cycling' : 'running', title: i.isEven ? 'Cycling' : 'Running', startedAt: s, endedAt: s.add(const Duration(minutes: 30)), durationSec: 1800, importedAt: s, avgHr: const Value(140)));
        }
      });

  for (final (phone, text) in const [('17pro', 1.0), ('se', 1.0), ('se', 1.6)]) {
    testWidgets('each rank on Profile opens its own ladder, and every step opens large ($phone, text $text)', (t) async {
      final d = await open(t, phone: phone, text: text);
      await d.go('/profile');
      await d.shot('profile');
      await d.tap(key('profile-strength-ladder'));
      expect(find.text('The ladder'), findsOneWidget);
      await d.shot('strength-ladder');
      d.router.pop();
      await d.settle();
      expect(find.text('Profile').hitTestable(), findsWidgets);

      await d.tap(key('profile-engine-ladder'));
      expect(find.text('The Engine ladder'), findsOneWidget);
      await d.shot('engine-ladder');
      await t.scrollUntilVisible(key('engine-you-are-here'), 300, scrollable: find.descendant(of: key('engine-ladder-list'), matching: find.byType(Scrollable)).first);
      await d.settle(6);
      await d.shot('engine-ladder-here');
      await d.tap(key('engine-step-1'));
      expect(find.text('2 of 19'), findsOneWidget);
      expect(find.textContaining('You are here'), findsOneWidget);
      await d.shot('engine-large');
      await d.tap(find.byTooltip('Next badge'));
      expect(find.text('Still ahead of you'), findsOneWidget);
      await d.tap(key('badge-viewer-close'));
      await t.scrollUntilVisible(find.text('Your best'), 300, scrollable: find.descendant(of: key('engine-ladder-list'), matching: find.byType(Scrollable)).first);
      await d.shot('engine-ladder-end');
      d.router.pop();
      await d.settle();
      expect(key('profile-engine-ladder'), findsOneWidget, reason: 'back on Profile, not in Cardio');
      await d.close();
    });

    testWidgets('the Cardio tab, the plan and the Engine ($phone, text $text)', (t) async {
      final d = await open(t, phone: phone, text: text);
      await d.go('/cardio');
      await d.shot('cardio');
      // The empty Sunday is not week 1: the plan begins tomorrow, with its days in view.
      expect(find.text('Your plan starts tomorrow'), findsOneWidget);
      expect(find.text('0 of 4 done'), findsOneWidget);
      expect(find.textContaining(' + '), findsNothing);
      await t.scrollUntilVisible(key('cardio-all-sessions'), 300, scrollable: find.byType(Scrollable).hitTestable().first);
      await d.shot('cardio-below');
      expect(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('session-label-')).evaluate().length, lessThanOrEqualTo(3));
      await d.tap(key('cardio-all-sessions'));
      expect(key('filter-all'), findsOneWidget);
      await t.scrollUntilVisible(key('cardio-see-ladder'), -300, scrollable: find.byType(Scrollable).hitTestable().first);
      await d.tap(key('cardio-see-ladder'));
      expect(find.text('The Engine ladder'), findsOneWidget);
      d.router.pop();
      await d.settle();
      await d.tap(key('cardio-numbers'));
      expect(key('stat-vo2'), findsOneWidget);
      await d.shot('engine');
      await d.tap(key('engine-ladder'));
      expect(find.text('The Engine ladder'), findsOneWidget);
      d.router.pop();
      await d.settle();

      await d.push('/cardio/plan');
      expect(find.text('Fitness plan · 12 weeks'), findsOneWidget);
      expect(find.textContaining('Improve VO2 max'), findsOneWidget);
      await d.shot('plan');
      await d.tap(key('phase-Build'));
      expect(find.textContaining('Weeks 5–8'), findsOneWidget);
      await d.tap(key('plan-menu'));
      await d.shot('plan-change');
      await d.close();
    });
  }

  testWidgets('a session of this week opens from the plan and from "Next"', (t) async {
    final d = await open(t, at: DateTime(2026, 12, 30, 9));
    await d.go('/cardio');
    expect(find.text('This week'), findsOneWidget);
    await d.shot('wednesday');
    await d.tap(key('cardio-rest'));
    expect(key('prep-start'), findsOneWidget);
    d.router.pop();
    await d.settle();
    await d.push('/cardio/plan');
    await d.shot('wednesday-plan');
    await d.tap(key('plan-next'));
    expect(key('prep-start'), findsOneWidget);
    await d.close();
  });

  testWidgets('a plan made before with an empty first week moves to Monday by itself', (t) async {
    final d = await open(t, old: true);
    await d.go('/cardio');
    expect(find.text('Your plan starts tomorrow'), findsOneWidget);
    await d.close();
  });

  for (final (phone, text) in const [('17pro', 1.0), ('se', 1.6)]) {
    testWidgets('a new plan asks when it starts, and starts then ($phone, text $text)', (t) async {
      final d = await open(t, phone: phone, text: text);
      await d.go('/cardio');
      await d.push('/cardio/setup');
      final page = find.byKey(const ValueKey('setup-next'));
      Future<void> next() => d.tap(const ValueKey('setup-next'));
      await d.tap(key('setup-health'));
      await next(); // goals, as before
      await d.tap(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('setup-run-')));
      await d.tap(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('setup-recency-')));
      await next(); // about
      await next(); // days
      await next(); // machines
      expect(find.text('When do you start?'), findsOneWidget);
      expect(page, findsNothing, reason: 'nothing is chosen, so there is nothing to go on with');
      await d.shot('start');
      expect(key('setup-start-monday'), findsNothing, reason: 'tomorrow is Monday');
      await d.tap(key('setup-start-other'));
      await d.tap(find.text('OK'));
      await d.settle();
      await t.scrollUntilVisible(key('setup-first'), 200, scrollable: find.byType(Scrollable).hitTestable().last);
      expect(find.textContaining(RegExp('monday 4 january', caseSensitive: false)), findsWidgets);
      await d.shot('start-review');
      await next();
      expect(find.textContaining('starts Sunday 3 January'), findsOneWidget);
      await d.tap(key('setup-replace'));
      await d.settle();
      expect(find.text('Your plan starts Mon 4 Jan'), findsOneWidget);
      await d.shot('start-later');
      await d.close();
    });
  }

  test('a plan begins this week while one of its days is left', () {
    final monday = DateTime(2026, 12, 21);
    expect(CardioPlanSpec.firstWeek(q, DateTime(2026, 12, 26)), monday);
    expect(CardioPlanSpec.firstWeek(q, DateTime(2026, 12, 27)), DateTime(2026, 12, 28));
    final spec = CardioPlanSpec(id: 'p', questionnaire: q, level: 3, created: DateTime(2026, 12, 27), begins: DateTime(2026, 12, 28));
    expect(CardioPlanSpec.decode(spec.encode()), spec);
    expect(CardioPlanSpec.decode(spec.encode())!.copyWith(questionnaire: q).start, DateTime(2026, 12, 28), reason: 'other days later never move the start');
  });

  test('the VO2 max a step asks for lands on that step', () {
    expect(engineSteps.length, 19);
    for (final s in engineSteps) {
      expect(engineRankFromPercentile(enginePercentileFrom(s) + 1e-6).name, s.name);
    }
  });
}
