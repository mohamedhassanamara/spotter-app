// Sets that are not all alike (2 × 4–6, then 1 × 20) and replacements, as a person types them into a routine of their own.
import 'package:drift/drift.dart' show Value, Variable, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/bootstrap.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/equipment.dart';
import 'package:spotter/core/domain/history.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/coach/data/coach_context.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/library/domain/exercise_info.dart';
import 'package:spotter/features/library/domain/similar_exercises.dart';
import 'package:spotter/features/program/data/program_repository.dart';
import 'package:spotter/features/program/domain/program.dart';
import 'package:spotter/features/workout/data/history_repository.dart';
import 'package:spotter/features/workout/data/routine_repository.dart';
import 'package:spotter/features/workout/data/routine_sync.dart';
import 'package:spotter/features/workout/data/session_repository.dart';
import 'package:spotter/features/workout/domain/set_targets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final now = DateTime(2026, 12, 20, 18);
  CoachContext coachWith(TrainingHistory h) => CoachContext(history: h, readiness: null, overloaded: const {}, freezes: const {}, increments: Increments.defaults, now: now);

  late AppDatabase db;
  late Map<String, ExerciseInfo> catalog;
  late RoutineRepository routines;
  late SessionRepository sessions;
  setUp(() async {
    ProgramRepository.forget();
    db = AppDatabase(NativeDatabase.memory());
    await bootstrapDatabase(db);
    catalog = await ExerciseRepository(db).watchCatalog().first;
    routines = RoutineRepository(db);
    sessions = SessionRepository(db);
  });
  tearDown(() => db.close());

  // (Sets that are all alike take their targets from the exercise.)
  List<String> setsOf(ActiveExercise e) => [
        for (final s in e.sets)
          '${s.isWarmup ? 'W ' : ''}${s.weight}x${s.reps} [${s.targetRepMin ?? e.row.repMin}-${s.targetRepMax ?? e.row.repMax}] rir ${s.isWarmup ? null : s.targetRir ?? e.row.targetRir}',
      ];

  Future<Map<String, List<String>>> plans(Program program) async {
    final coach = coachWith(await HistoryRepository(db).load(catalog));
    return {
      for (final r in await routines.watchRoutines().first)
        r.routine.name: [
          for (final e in (await sessions.plan(name: 'x', coach: coach, catalog: catalog, routine: r, program: program)).exercises)
            '${e.row.exerciseId} ${e.row.restSeconds} ${e.row.supersetGroup != null} ${setsOf(e).join(', ')}',
        ],
    };
  }

  test('typed in by hand, a whole program starts the very same workouts as the program itself', () async {
    final program = await ProgramRepository.load();
    for (final r in await routines.watchRoutines().first) {
      final id = await sessions.start(name: r.routine.name, coach: coachWith(TrainingHistory.empty), catalog: catalog, routine: r, program: program);
      await db.customUpdate('UPDATE workout_sets SET weight = 40, reps = target_rep_max, rpe = 10, completed = 1, completed_at = 1 '
          'WHERE is_warmup = 0 AND session_exercise_id IN (SELECT id FROM session_exercises WHERE session_id = ?)', variables: [Variable(id)]);
      await db.customUpdate("UPDATE sessions SET status = 'finished', started_at = ?, ended_at = ? WHERE id = ?",
          variables: [Variable(now.subtract(const Duration(days: 7))), Variable(now.subtract(const Duration(days: 7, hours: -1))), Variable(id)]);
    }
    final before = await plans(program);
    expect(before, isNotEmpty);
    expect(before.values.expand((x) => x).any((x) => x.contains('[4-6]') && x.contains('[20-20]')), isTrue);
    for (final r in await routines.watchRoutines().first) {
      for (final e in r.exercises) {
        final t = routineTargets(e, program, compound: catalog[e.exerciseId]!.isCompound);
        await (db.update(db.routineExercises)..where((x) => x.id.equals(e.id))).write(const RoutineExercisesCompanion(programSlots: Value(null)));
        final plain = await (db.select(db.routineExercises)..where((x) => x.id.equals(e.id))).getSingle();
        await routines.setTargets(plain, t.sets, warmups: t.warmups);
      }
    }
    // (No row follows a slot any more; the program only lends its warm-up ladder.)
    expect(await plans(program), before);
  });

  group('a routine of my own', () {
    late int id;
    late RoutineWithExercises routine;
    final coach = coachWith(TrainingHistory.empty);
    Future<RoutineWithExercises> read() async => (await routines.watchRoutine(id).first)!;
    setUp(() async {
      id = await routines.create('Mine');
      await routines.addExercise(id, catalog['Barbell_Bench_Press_-_Medium_Grip']!, const SettingsModel());
      await routines.addExercise(id, catalog['Side_Lateral_Raise']!, const SettingsModel());
      final row = (await read()).exercises.first;
      await routines.setTargets(row, const [PlannedSet(4, 6, 0), PlannedSet(4, 6, 0), PlannedSet(20, 20, 0)]);
      await routines.setAlternatives(row, ['Dumbbell_Bench_Press', 'Leverage_Chest_Press', 'Dumbbell_Bench_Press', row.exerciseId]);
      routine = await read();
    });
    Future<ActiveSession> start() async {
      await sessions.start(name: 'Mine', coach: coach, catalog: catalog, routine: routine, program: Program.none);
      return (await sessions.watchActive().first)!;
    }
    List<int?> ranges(ActiveExercise e) => [for (final s in e.sets) if (!s.isWarmup) s.targetRepMax];

    test('starts with its sets, and lists each replacement once', () async {
      expect(decodeAlternatives(routine.exercises.first.alternatives), ['Dumbbell_Bench_Press', 'Leverage_Chest_Press']);
      expect(ranges((await start()).exercises.first), [6, 6, 20]);
    });

    test('sets that are all alike are an ordinary row again', () async {
      await routines.setTargets(routine.exercises.first, List.filled(3, const PlannedSet(8, 10, 1)));
      final r = (await read()).exercises.first;
      expect((r.setTargets, r.repMin, r.repMax, r.targetSets, r.targetRir), (null, 8, 10, 3, 1));
    });

    test('the machine is taken: a replacement takes all the sets, and the routine does not change', () async {
      var s = await start();
      await sessions.replaceExercise(old: s.exercises.first, info: catalog['Leverage_Chest_Press']!, coach: coach);
      s = (await sessions.watchActive().first)!;
      expect(s.exercises.first.row.exerciseId, 'Leverage_Chest_Press');
      expect(ranges(s.exercises.first), [6, 6, 20]);
      final diff = diffSessionAgainstRoutine(session: s.exercises, routine: routine.exercises, catalog: catalog);
      expect([...diff.added, ...diff.removed, ...diff.replaced, ...diff.setCounts, ...diff.targets], isEmpty);
      expect(diff.reordered, isFalse);
      await updateRoutineFromSession(db: db, routineId: id, session: s.exercises, catalog: catalog);
      final r = (await read()).exercises.first;
      expect((r.exerciseId, r.setTargets, r.alternatives), (routine.exercises.first.exerciseId, routine.exercises.first.setTargets, routine.exercises.first.alternatives));
    });

    test('it breaks half-way: only what is still open goes on, and the routine does not change', () async {
      var s = await start();
      final done = s.exercises.first.sets.firstWhere((x) => !x.isWarmup);
      await db.customUpdate('UPDATE workout_sets SET completed = 1 WHERE id = ?', variables: [Variable(done.id)], updates: {db.workoutSets});
      s = (await sessions.watchActive().first)!;
      await sessions.replaceExercise(old: s.exercises.first, info: catalog['Dumbbell_Bench_Press']!, coach: coach);
      s = (await sessions.watchActive().first)!;
      expect([for (final e in s.exercises) e.row.exerciseId], ['Barbell_Bench_Press_-_Medium_Grip', 'Dumbbell_Bench_Press', 'Side_Lateral_Raise']);
      expect(ranges(s.exercises[0]), [6]);
      expect(ranges(s.exercises[1]), [6, 20]);
      final diff = diffSessionAgainstRoutine(session: s.exercises, routine: routine.exercises, catalog: catalog);
      expect([...diff.added, ...diff.removed, ...diff.replaced, ...diff.setCounts, ...diff.targets], isEmpty);
      await updateRoutineFromSession(db: db, routineId: id, session: s.exercises, catalog: catalog);
      final after = (await read()).exercises;
      expect([for (final r in after) (r.exerciseId, r.targetSets, r.setTargets)], [for (final r in routine.exercises) (r.exerciseId, r.targetSets, r.setTargets)]);
    });

    test('making a replacement the main exercise trades their places', () async {
      await routines.replaceExercise(routine.exercises.first, catalog['Leverage_Chest_Press']!, program: Program.none, catalog: catalog.values);
      final r = (await read()).exercises.first;
      expect(r.exerciseId, 'Leverage_Chest_Press');
      expect(decodeAlternatives(r.alternatives), ['Dumbbell_Bench_Press', 'Barbell_Bench_Press_-_Medium_Grip']);
      expect(r.setTargets, routine.exercises.first.setTargets);
    });
  });

  test('suggested replacements train the same and are common lifts first', () {
    List<String> of(String id) => [for (final e in similarExercises(catalog[id]!, catalog.values)) e.id];
    expect(of('Barbell_Bench_Press_-_Medium_Grip').take(3).toSet(), {'Dumbbell_Bench_Press', 'Leverage_Chest_Press', 'Smith_Machine_Bench_Press'});
    expect(of('Side_Lateral_Raise').take(2).toSet(), {'sp_cable_lateral_raise', 'sp_standing_machine_lateral_raise'});
    expect(of('Barbell_Squat'), isNot(contains('Barbell_Squat')));
  });
}
