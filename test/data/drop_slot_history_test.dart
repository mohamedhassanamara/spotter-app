// A drop set carries no rep range of its own: in history it belongs to the slot of the working set above it, so the drop after a
// Chest Press 1×20 back-off set is read with the ×20 slot (the big-jump readiness credit needs it), not with the 8–10 slot.
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/training.dart';
import 'package:spotter/features/coach/domain/suggestion_engine.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/workout/data/history_repository.dart';

import '../support/library_ids.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('the drop after the ×20 set is in the ×20 slot\'s log and earns its readiness credit', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await ExerciseRepository(db).ensureSeeded();
    final catalog = await ExerciseRepository(db).watchCatalog().first;
    final id = v2('Barbell_Curl');
    final at = DateTime(2026, 11, 20, 18);
    final sid = await db.into(db.sessions).insert(SessionsCompanion.insert(
        name: 'Push', startedAt: at, status: const Value('finished'), endedAt: Value(at.add(const Duration(hours: 1)))));
    final ex = await db.into(db.sessionExercises).insert(SessionExercisesCompanion.insert(
        sessionId: sid, exerciseId: id, position: 0, repMin: 8, repMax: 10, targetSets: 2, restSeconds: 90));
    var pos = 0;
    Future<void> set(double kg, int reps, {RepRange? range, bool drop = false}) => db.into(db.workoutSets).insert(WorkoutSetsCompanion.insert(
          sessionExerciseId: ex,
          position: pos++,
          weight: Value(kg),
          reps: Value(reps),
          rpe: const Value(10),
          completed: const Value(true),
          setType: Value(drop ? 'drop' : null),
          targetRepMin: Value(range?.min),
          targetRepMax: Value(range?.max),
        ));
    await set(50, 9, range: const RepRange(8, 10));
    await set(40, 4, drop: true); // after the 8–10 set: stays with it
    await set(35, 22, range: const RepRange(20, 20));
    await set(27.5, 10, drop: true);

    final h = await HistoryRepository(db).load(catalog);
    final twenty = h.logsForRange(id, const RepRange(20, 20), slots: const [RepRange(8, 10), RepRange(20, 20)]).single;
    expect([for (final s in twenty.sets) (s.weight, s.reps, s.isDrop)], [(35.0, 22, false), (27.5, 10, true)]);
    final heavy = h.logsForRange(id, const RepRange(8, 10), slots: const [RepRange(8, 10), RepRange(20, 20)]).single;
    expect([for (final s in heavy.sets) (s.weight, s.reps, s.isDrop)], [(50.0, 9, false), (40.0, 4, true)]);
    expect(SuggestionEngine.creditDrop(twenty, 35)?.reps, 10);
  });
}
