// Making and changing a routine: several exercises at once, sets that are not all alike, replacements, and nothing squeezed on a small phone.
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/library/presentation/library_screen.dart';
import 'package:spotter/features/program/data/starter_plan_installer.dart';
import 'package:spotter/features/program/domain/starter_plans.dart';
import 'package:spotter/features/workout/domain/set_targets.dart';
import 'package:spotter/router.dart';

import '../shots/app_driver.dart';

void main() {
  for (final (phone, text) in [('17pro', 1.0), ('se', 1.0), ('se', 1.6)]) {
    testWidgets('a routine is changed in its editor ($phone, text $text)', (tester) async {
      late int push;
      final a = await AppDriver.open(tester, 'routine-$phone-$text', phone: phone, text: text, seed: (db, now) async {
        push = (await StarterPlanInstaller(db).install(StarterPlan.pushPullLegs, now: now)).first;
      });
      Future<List<RoutineExercise>> rows() async => (await tester.runAsync(() => (a.db.select(a.db.routineExercises)
            ..where((t) => t.routineId.equals(push))
            ..orderBy([(t) => OrderingTerm.asc(t.position)]))
          .get()))!;
      await a.push(Routes.routine(push));
      await a.shot('editor');
      final bench = (await rows()).first;
      expect(find.byKey(ValueKey('replacements-${bench.id}')), findsOneWidget, reason: 'the plan came with replacements');

      // 3 × 6–8, then one of 20.
      await a.tap(find.byKey(ValueKey('edit-${bench.id}')));
      await a.shot('sheet');
      await a.tap(find.byKey(const ValueKey('open-block-0')));
      await a.shot('sets');
      await a.tap(find.byKey(const ValueKey('range-0-4-6')));
      await a.tap(find.byKey(const ValueKey('sets-0-minus')));
      await a.tap(find.byKey(const ValueKey('open-block-0')));
      await a.tap(find.byKey(const ValueKey('add-1x20')));
      expect(PlannedSet.decodeAll((await rows()).first.setTargets), const [PlannedSet(4, 6, 2), PlannedSet(4, 6, 2), PlannedSet(20, 20, 2)]);
      expect((await rows()).first.targetSets, 3);
      await a.shot('mixed');

      // Replacements: one more.
      await a.tap(find.byKey(const ValueKey('add-replacements')));
      await a.shot('choose');
      await a.tap(find.byKey(const ValueKey('tick-Smith_Machine_Bench_Press')));
      await a.tap(find.byKey(const ValueKey('replacements-done')));
      expect(decodeAlternatives((await rows()).first.alternatives), ['Dumbbell_Bench_Press', 'Leverage_Chest_Press', 'Smith_Machine_Bench_Press']);
      await a.tap(find.byKey(const ValueKey('exercise-done')));
      await a.shot('after');

      // Remove, and take it back.
      final before = await rows();
      await a.tap(find.byKey(ValueKey('edit-${bench.id}')));
      await a.tap(find.byKey(ValueKey('remove-${bench.id}')));
      expect(await rows(), hasLength(before.length - 1));
      await a.tap(find.text('Undo'));
      expect(await rows(), before);

      // Two more, in the order they were ticked.
      await a.tap(find.byKey(const ValueKey('add-exercises')));
      await tester.enterText(find.byType(TextField).first, 'cable fly');
      await a.settle();
      await a.settle();
      Finder tile(String id) => find.byWidgetPredicate((w) => w is ExerciseListTile && w.exercise.id == id);
      final two = [for (final e in find.byType(ExerciseListTile).hitTestable().evaluate().take(2)) (e.widget as ExerciseListTile).exercise.id];
      for (final id in two.reversed) {
        await tester.tap(tile(id));
        await a.settle(8);
      }
      await a.shot('pick');
      await a.tap(find.byKey(const ValueKey('add-picked')));
      expect([for (final r in (await rows()).skip(before.length)) r.exerciseId], [two[1], two[0]]);
      expect(find.byKey(const ValueKey('add-exercises')), findsOneWidget);
      await a.close();
    });
  }
}
