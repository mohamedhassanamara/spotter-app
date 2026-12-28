// The machine is taken: in a workout, two taps go to one of the routine's own replacements, with the same sets.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:spotter/core/domain/equipment.dart';
import 'package:spotter/core/domain/history.dart';
import 'package:spotter/features/coach/data/coach_context.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/program/data/starter_plan_installer.dart';
import 'package:spotter/features/program/domain/program.dart';
import 'package:spotter/features/program/domain/starter_plans.dart';
import 'package:spotter/features/workout/data/routine_repository.dart';
import 'package:spotter/features/workout/data/session_repository.dart';
import 'package:spotter/features/workout/domain/set_targets.dart';
import 'package:spotter/router.dart';

import '../shots/app_driver.dart';

void main() {
  for (final (phone, text) in [('17pro', 1.0), ('se', 1.6)]) {
    testWidgets('switching to a replacement and back ($phone, text $text)', (tester) async {
      final a = await AppDriver.open(tester, 'switch-$phone', phone: phone, text: text, seed: (db, now) async {
        await StarterPlanInstaller(db).install(StarterPlan.pushPullLegs, now: now);
        final routines = RoutineRepository(db);
        await routines.setTargets((await routines.watchRoutines().first).first.exercises.first, const [PlannedSet(4, 6, 0), PlannedSet(4, 6, 0), PlannedSet(20, 20, 0)]);
        await SessionRepository(db).start(
          name: 'Push',
          coach: CoachContext(history: TrainingHistory.empty, readiness: null, overloaded: const {}, freezes: const {}, increments: Increments.defaults, now: now),
          catalog: await ExerciseRepository(db).watchCatalog().first,
          routine: (await routines.watchRoutines().first).first,
          program: Program.none,
        );
      });
      Future<ActiveSession> session() async => (await tester.runAsync(() => SessionRepository(a.db).watchActive().first))!;
      await a.push(Routes.workout);
      final first = (await session()).exercises.first;
      await a.tap(find.byKey(ValueKey('menu-${first.row.id}')));
      await a.shot('menu');
      await a.tap('Replace');
      await a.shot('replace');
      await a.tap(find.byKey(const ValueKey('pick-Dumbbell_Bench_Press')));
      var now = (await session()).exercises.first;
      expect(now.row.exerciseId, 'Dumbbell_Bench_Press');
      expect([for (final s in now.sets) if (!s.isWarmup) (s.targetRepMin, s.targetRepMax)], [(4, 6), (4, 6), (20, 20)]);
      await a.shot('switched');

      // The bench is free again.
      await a.tap(find.byKey(ValueKey('menu-${now.row.id}')));
      await a.tap('Replace');
      await a.tap(find.byKey(const ValueKey('pick-Barbell_Bench_Press_-_Medium_Grip')));
      now = (await session()).exercises.first;
      expect(now.row.exerciseId, 'Barbell_Bench_Press_-_Medium_Grip');
      expect([for (final s in now.sets) if (!s.isWarmup) (s.targetRepMin, s.targetRepMax)], [(4, 6), (4, 6), (20, 20)]);
      await a.close();
    });
  }
}
