import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/equipment.dart';
import 'package:spotter/core/domain/history.dart';
import 'package:spotter/core/domain/training.dart';
import 'package:spotter/features/coach/data/coach_context.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/readiness/domain/readiness.dart';
import 'package:spotter/features/workout/data/history_repository.dart';
import 'package:spotter/features/workout/data/session_repository.dart';
import 'package:spotter/features/workout/domain/lighter_switch.dart';
import 'package:spotter/features/workout/domain/set_kinds.dart';

import '../support/library_ids.dart';
import 'app_driver.dart';

const _lifts = [('Barbell_Bench_Press_-_Medium_Grip', RepRange(6, 8), 80.0, [8, 7, 6]), ('Side_Lateral_Raise', RepRange(12, 15), 10.0, [15, 13, 12]), ('Pullups', RepRange(6, 10), 0.0, [9, 8, 7])];

/// A workout on a [band] day, with last week's full session before it ([lastWeek] false: the history [db] already has).
Future<void> lighterWorkout(AppDatabase db, DateTime now, ReadinessBand band, {bool lastWeek = true}) async {
  final catalog = await ExerciseRepository(db).watchCatalog().first, sessions = SessionRepository(db);
  for (final (ago, b) in [if (lastWeek) (7, ReadinessBand.green), (0, band)]) {
    final c = CoachContext(
      history: ago > 0 ? TrainingHistory.empty : await HistoryRepository(db).load(catalog),
      readiness: ReadinessResult(
        date: now, score: switch (b) { ReadinessBand.green => 70, ReadinessBand.yellow => 46, _ => 30 }, band: b, calibrating: false, baselineDays: 30, combinedZ: 0, reason: '', missing: const [], //
        hrv: const MetricReading(), restingHr: const MetricReading(), sleep: const MetricReading(),
      ),
      overloaded: const {}, freezes: const {}, increments: Increments.defaults, now: now, bodyweight: 80, bodyweightLoaded: {v2('Pullups')}, //
    );
    final at = now.subtract(Duration(days: ago, minutes: 4)), id = await sessions.start(name: 'Upper A', coach: c, catalog: catalog);
    await (db.update(db.sessions)..where((t) => t.id.equals(id))).write(SessionsCompanion(startedAt: Value(at)));
    for (final (ex, range, kg, reps) in _lifts) {
      await sessions.addExercise(sessionId: id, info: catalog[v2(ex)]!, range: range, targetSets: 3, restSeconds: 120, targetRir: 0, coach: c);
      if (ago == 0) continue;
      final e = (await sessions.loadActive())!.exercises.last;
      for (final (i, s) in e.sets.where((s) => s.isWorkingSet).indexed) {
        await sessions.completeSet(s, weight: kg, reps: reps[i], rpe: 10, isWarmup: false, now: at, exerciseRepMin: range.min);
      }
      await (db.update(db.sessionExercises)..where((t) => t.id.equals(e.row.id))).write(const SessionExercisesCompanion(suggestionKind: Value('none')));
    }
    if (ago > 0) await (db.update(db.sessions)..where((t) => t.id.equals(id))).write(SessionsCompanion(status: const Value('finished'), endedAt: Value(at)));
  }
}

/// Yellow and Red days in the logger: the plan, the switch for the workout and for one exercise, and the line to beat. Pictures with LOOK=<folder>.
void main() {
  for (final (phone, text) in const [('17pro', 1.0), ('se', 1.3)]) {
    for (final band in [ReadinessBand.yellow, ReadinessBand.red]) {
      testWidgets('a ${band.name} day on $phone at text $text', (t) async {
        final now = DateTime(2027, 1, 4, 18);
        final d = await AppDriver.open(t, 'l-${band.name}-$phone', phone: phone, text: text, at: now, seed: (db, at) => lighterWorkout(db, at, band));
        Future<List<ActiveExercise>> exercises() async => (await t.runAsync(() => SessionRepository(d.db).loadActive()))!.exercises;
        await d.go('/workout', 30);
        await d.shot('plan');
        expect(find.byKey(const ValueKey('lighter-day')), findsOneWidget);
        final bench = (await exercises()).first;
        expect(bench.sets.where((s) => s.isWorkingSet).map((s) => s.weight), band == ReadinessBand.red ? everyElement(lessThan(80)) : [80, 75, 75]);

        // The first set done as planned: the line moves.
        await t.ensureVisible(find.byTooltip('Complete set').first);
        await d.settle(4);
        await t.tap(find.byTooltip('Complete set').first);
        await d.settle(20);
        await d.shot('one-done');
        expect((await exercises()).first.sets.where((s) => s.completed), hasLength(1));

        // I feel good: every open set at last time's weight, the drops and split halves gone.
        await t.drag(find.byType(CustomScrollView).first, const Offset(0, 900));
        await d.settle(6);
        await t.ensureVisible(find.byKey(const ValueKey('day-full')));
        await t.tap(find.byKey(const ValueKey('day-full')));
        await d.settle(20);
        await d.shot('full');
        final full = await exercises();
        for (final e in full) {
          expect(LighterSwitch.of(e)!.isFull, isTrue);
        }
        expect(full[1].sets.where((s) => s.isWorkingSet).map((s) => (s.weight, s.reps)), [(10, 15), (10, 13), (10, 12)]);
        expect(full.expand((e) => e.sets).where(isLighterFollowUp), isEmpty);

        // One exercise back to its lighter plan.
        final chip = find.byKey(ValueKey('lighter-switch-${full[1].row.id}'));
        await t.scrollUntilVisible(chip, 120, scrollable: find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first);
        await t.ensureVisible(chip);
        await t.drag(find.byType(CustomScrollView).first, const Offset(0, 160));
        await d.settle(10);
        await t.tap(chip);
        await d.settle(20);
        await d.shot('one-back');
        final back = await exercises();
        expect((LighterSwitch.of(back[1])!.isFull, LighterSwitch.of(back[2])!.isFull), (false, true));
        expect(back[1].sets.where(isLighterFollowUp), isNotEmpty);
        await t.drag(find.byType(CustomScrollView).first, const Offset(0, -900));
        await d.settle(10);
        await d.shot('bottom');
        // The pull-ups back too: split sets, where the plan has them.
        final last = find.byKey(ValueKey('lighter-switch-${full[2].row.id}'));
        await t.ensureVisible(last);
        await t.drag(find.byType(CustomScrollView).first, const Offset(0, 160));
        await d.settle(10);
        await t.tap(last);
        await d.settle(20);
        expect((await exercises())[2].sets.where((s) => s.technique == lighterSplitTechnique), isNotEmpty);
        await d.shot('split');
        await d.close();
      });
    }
  }
}
