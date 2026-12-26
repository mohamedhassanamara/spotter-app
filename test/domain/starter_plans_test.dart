// The starter plans are balanced, use exercises the library has, and install as ordinary routines.
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/program/data/starter_plan_installer.dart';
import 'package:spotter/features/program/domain/starter_plans.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('every exercise exists, and every plan installs complete, after what is there', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await ExerciseRepository(db).ensureSeeded();
    final known = {for (final e in await db.select(db.exercises).get()) e.id};
    var rows = 0;
    for (final plan in StarterPlan.all) {
      for (final d in plan.days) {
        for (final e in d.exercises) {
          expect(known, contains(e.id), reason: '${plan.name}: ${e.name}');
        }
        rows += d.exercises.length;
      }
      final ids = await StarterPlanInstaller(db).install(plan, now: DateTime(2027));
      expect(ids, hasLength(plan.days.length));
    }
    expect(await db.select(db.routineExercises).get(), hasLength(rows));
    final positions = [for (final r in await db.select(db.routines).get()) r.position];
    expect(positions.toSet(), hasLength(positions.length));
  });

  test('each plan trains push, pull and legs, and a day takes 35 to 80 minutes', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await ExerciseRepository(db).ensureSeeded();
    final muscles = {for (final e in await db.select(db.exercises).get()) e.id: e.primaryMuscles};
    for (final plan in StarterPlan.all) {
      final hit = plan.days.expand((d) => d.exercises).map((e) => muscles[e.id]!).join();
      for (final m in ['chest', 'shoulders', 'biceps', 'triceps', 'quadriceps', 'hamstrings']) {
        expect(hit, contains(m), reason: '${plan.name} misses $m');
      }
      expect(hit.contains('lats') || hit.contains('middle back'), isTrue, reason: '${plan.name} misses the back');
      for (final d in plan.days) {
        expect(d.minutes, inInclusiveRange(35, 80), reason: '${plan.name}, ${d.name}');
      }
    }
  });

  test('the number of days picks the plan', () {
    expect([for (var d = 2; d <= 6; d++) StarterPlan.forDays(d).id], ['full_body', 'full_body', 'upper_lower', 'push_pull_legs', 'push_pull_legs']);
  });
}
