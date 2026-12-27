// Logger v3: a working set logged below the range gets a suggested drop directly under it (dimmed until ticked, removable, pruned
// at Finish when ignored), never after warm-ups, never twice, and never where failure is forbidden.
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/equipment.dart';
import 'package:spotter/core/domain/gym.dart';
import 'package:spotter/core/domain/history.dart';
import 'package:spotter/core/domain/training.dart';
import 'package:spotter/features/coach/data/coach_context.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/library/domain/exercise_info.dart';
import 'package:spotter/features/workout/data/session_repository.dart';
import 'package:spotter/features/workout/domain/drop_suggestions.dart';
import 'package:spotter/features/workout/domain/set_kinds.dart';

import '../support/library_ids.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final now = DateTime(2026, 12, 1, 18);
  final coach = CoachContext(
    history: TrainingHistory.empty,
    readiness: null,
    overloaded: const {},
    freezes: const {},
    increments: Increments.defaults,
    now: now,
  );
  final grid = WeightGrid([for (var w = 2.5; w <= 100; w += 2.5) w]);

  late AppDatabase db;
  late SessionRepository sessions;
  late Map<String, ExerciseInfo> catalog;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    final ex = ExerciseRepository(db);
    await ex.ensureSeeded();
    catalog = await ex.watchCatalog().first;
    sessions = SessionRepository(db);
  });
  tearDown(() => db.close());

  Future<ActiveExercise> exercise() async => (await sessions.watchActive().first)!.exercises.single;

  Future<WorkoutSet> logFirst({required double weight, required int reps, bool warmup = false}) async {
    final id = await sessions.start(name: 'T', coach: coach, catalog: catalog);
    await sessions.addExercise(
        sessionId: id, info: catalog[v2('Barbell_Curl')]!, range: const RepRange(8, 12), targetSets: 2, restSeconds: 90, targetRir: 0, coach: coach);
    final ex = await exercise();
    final s = warmup ? ex.sets.firstWhere((x) => x.isWarmup, orElse: () => ex.sets.first) : ex.sets.firstWhere((x) => x.isWorkingSet);
    await sessions.updateSet(s.id, weight: weight, reps: reps, isWarmup: warmup);
    final row = (await sessions.workoutSet(s.id))!;
    await sessions.completeSet(row, weight: weight, reps: reps, rpe: 10, isWarmup: warmup, now: now, exerciseRepMin: 8);
    return (await sessions.workoutSet(s.id))!;
  }

  test('a missed working set gets a suggested drop right under it: 20–25 % lighter, aim from the e1RM, with the marker reason', () async {
    final done = await logFirst(weight: 40, reps: 5);
    final r = await sessions.suggestMissedDrop(done, grid: grid, exerciseRepMin: 8);
    expect(r.id, isNotNull);
    expect(r.note, isNull);
    final sets = (await exercise()).sets;
    final i = sets.indexWhere((x) => x.id == done.id);
    final drop = sets[i + 1];
    expect(drop.id, r.id);
    expect(drop.kind, SetKind.drop);
    expect(drop.technique, suggestedDropTechnique);
    expect(drop.completed, isFalse, reason: 'dimmed until ticked');
    expect(drop.weight, 30, reason: '−25 %; −20 % (32) is not on the 2.5 kg grid');
    expect(drop.reps, dropAim(weight: 40, reps: 5, dropWeight: 30));
    expect(drop.targetRir, 0, reason: 'to failure');
    expect(drop.adjustReason, missedRangeDropReason);
    expect(sets[i + 2].isWorkingSet, isTrue, reason: 'set 2 comes after the drop');

    // Never twice (a second call re-targets the same row); a weight change on the set above does not move a suggested drop.
    expect((await sessions.suggestMissedDrop(done, grid: grid, exerciseRepMin: 8)).id, r.id);
    expect((await exercise()).sets.where((x) => x.kind == SetKind.drop), hasLength(1));
    await sessions.refreshDrops(done.id, increment: 2.5, grid: grid);
    expect((await sessions.workoutSet(r.id!))!.weight, 30);
  });

  test('no drop inside the range, after a warm-up, or where failure is forbidden (rest-and-repeat note instead)', () async {
    final inRange = await logFirst(weight: 40, reps: 8);
    expect((await sessions.suggestMissedDrop(inRange, grid: grid, exerciseRepMin: 8)).id, isNull);
    await db.close();

    db = AppDatabase(NativeDatabase.memory());
    await ExerciseRepository(db).ensureSeeded();
    sessions = SessionRepository(db);
    final warm = await logFirst(weight: 20, reps: 5, warmup: true);
    expect((await sessions.suggestMissedDrop(warm, grid: grid, exerciseRepMin: 8)).id, isNull);
    await db.close();

    db = AppDatabase(NativeDatabase.memory());
    await ExerciseRepository(db).ensureSeeded();
    sessions = SessionRepository(db);
    final unsafe = await logFirst(weight: 40, reps: 5);
    final r = await sessions.suggestMissedDrop(unsafe, grid: grid, exerciseRepMin: 8, failureAllowed: false);
    expect(r.id, isNull);
    expect(r.note, restAndRepeatNote);
    expect((await exercise()).sets.where((x) => x.kind == SetKind.drop), isEmpty);
  });
}
