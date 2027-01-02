import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/dates.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_plan.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/plan_generator.dart';
import 'package:spotter/features/cardio/domain/plan_json.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/domain/starting_level.dart';
import 'package:spotter/features/cardio/domain/session_text.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart' show BiologicalSex;
import 'package:spotter/features/readiness/domain/metrics_aggregator.dart' show TimedValue;

import '../support/demo_data.dart';
import '../support/fake_cardio.dart';
import 'app_driver.dart';

/// The weekly cardio report on two phones: on the Cardio tab, in full, and from the plan. Pictures only with LOOK=<folder>.
void main() {
  final begins = DateTime(2026, 11, 23);
  for (final (phone, text) in const [('17pro', 1.0), ('se', 1.3)]) {
    for (final (name, day, mixed) in const [('clean', 19, false), ('mixed', 21, true)]) {
      testWidgets('the weekly report, $name, on $phone at text $text', (t) async {
        final now = addDays(begins, day).add(const Duration(hours: 19, minutes: 30));
        final d = await AppDriver.open(
          t,
          'w-$name-$phone',
          phone: phone,
          text: text,
          at: now,
          overrides: [
            cardioHealthSourceProvider.overrideWithValue(FakeCardioHealthSource(
              vo2Samples: [for (final (i, v) in const [(-5, 44.0), (9, 44.6), (17, 45.1)]) TimedValue(addDays(begins, i), addDays(begins, i), v)],
              profileValue: CardioProfile(dateOfBirth: DateTime(1995, 5, 4), sex: BiologicalSex.male),
            )),
          ],
          seed: (db, at) async {
            await fillDemo(db, at: at);
            const q = Questionnaire(raceGoal: RaceGoal.r10k, runAbility: RunAbility.thirtyPlus, preferredWeekdays: {1, 3, 6}, equipment: Equipment(treadmill: true), age: 31, sex: BiologicalSex.male);
            final spec = await CardioPlanController(db).create(q, level: 10, now: begins);
            final plan = generatePlan(spec.input);
            for (final s in plan.weeks.take(3).expand((w) => w.sessions)) {
              final bad = mixed && s.week == 3, i = plan.weeks[s.week - 1].sessions.indexOf(s);
              if (bad && i == 2) continue; // never done
              final start = plan.dateOf(s).add(const Duration(hours: 18));
              await db.into(db.importedSessions).insert(ImportedSessionsCompanion.insert(
                    healthWorkoutId: 'w-${s.key}', activityType: 'running', title: sessionTitle(s), startedAt: start, endedAt: start.add(Duration(seconds: s.seconds)), durationSec: s.seconds, importedAt: start, //
                    avgHr: const Value(144), load: Value(s.load), planId: Value(spec.id), planKey: Value(s.key), completionPct: const Value(100), planWeek: Value(s.week), plannedJson: Value(jsonEncode(plannedSessionToJson(s))),
                    inZonePct: Value(bad && i == 0 ? 48 : 81), aboveZonePct: Value(bad && i == 0 ? 44 : 6), rating: Value(bad && i == 1 ? 'hard' : 'justRight'), xpEarned: const Value(45),
                  ));
            }
          },
        );
        await d.go('/cardio', 30);
        expect(find.byKey(const ValueKey('cardio-report')), findsOneWidget);
        await t.ensureVisible(find.byKey(const ValueKey('cardio-report')));
        await d.settle(6);
        await d.shot('tab');
        await d.tap(const ValueKey('cardio-see-report'), 20);
        expect(find.byKey(const ValueKey('report-dates')), findsOneWidget);
        await d.shot('report');
        await t.drag(find.byType(Scrollable).hitTestable().last, const Offset(0, -620), warnIfMissed: false);
        await d.settle(10);
        await d.shot('report-2');
        d.router.pop();
        await d.settle(8);
        await d.push('/cardio/plan');
        final old = find.byKey(const ValueKey('plan-week-2'));
        await t.ensureVisible(old);
        await d.settle(4);
        await t.tap(find.descendant(of: old, matching: find.textContaining('Week 2')).first);
        await d.settle(14);
        expect(find.byKey(const ValueKey('plan-report-2')), findsOneWidget);
        await d.shot('plan');
        await d.close();
      });
    }
  }
}
