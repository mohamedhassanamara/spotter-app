import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/bootstrap.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/muscles.dart';
import 'package:spotter/core/domain/training.dart';
import 'package:spotter/features/gamification/domain/quests.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/library/domain/exercise_info.dart';
import 'package:spotter/features/store/data/daily_task_log.dart';
import 'package:spotter/features/store/domain/daily_tasks.dart';
import 'package:spotter/features/workout/data/finish_service.dart';
import 'package:spotter/features/workout/data/history_repository.dart';
import 'package:spotter/features/workout/data/session_writer.dart';

const _bench = 'Barbell_Bench_Press_-_Medium_Grip';
const _pulldown = 'Wide-Grip_Lat_Pulldown';

/// Overrides never cost the day's tasks: a correct override (heavier, still in the rep range, even taken to failure) and the
/// guardrail freeze it may draw from earlier sessions leave the tasks the workout did ready to claim.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  late Map<String, ExerciseInfo> catalog;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await bootstrapDatabase(db);
    catalog = await ExerciseRepository(db).watchCatalog().first;
  });
  tearDown(() => db.close());

  /// One workout; every working set has an 8–12 range at 2 RIR.
  Future<SessionSummary> lift(DateTime start, List<(String, double?, List<(double, int, double?)>)> exercises) async {
    final end = start.add(const Duration(minutes: 50));
    final id = await writeSession(db, name: 'Upper', startedAt: start, endedAt: end, source: 'app', exercises: [
      for (final (ex, suggested, sets) in exercises)
        WrittenExercise(exerciseId: ex, suggestedWeight: suggested, sets: [
          for (final (i, (w, r, rpe)) in sets.indexed) WrittenSet(warmup: false, weight: w, reps: r, rpe: rpe, at: start.add(Duration(minutes: 5 + i * 3))),
        ]),
    ]);
    final exIds = [for (final e in await (db.select(db.sessionExercises)..where((t) => t.sessionId.equals(id))).get()) e.id];
    await (db.update(db.workoutSets)..where((t) => t.sessionExerciseId.isIn(exIds)))
        .write(const WorkoutSetsCompanion(targetRepMin: Value(8), targetRepMax: Value(12), targetRir: Value(2)));
    return FinishService(db).finish(sessionId: id, now: end, catalog: catalog, settings: const SettingsModel(), endedAt: end);
  }

  test('the 17th asks for 2 regions, a set to failure and a record', () {
    expect(dailyTasksFor(DateTime(2026, 12, 17)), [DailyTaskKind.regions, DailyTaskKind.toFailure, DailyTaskKind.pr]);
  });

  test('ROOT CAUSE: in-range overrides to failure trip the guardrail, and the tasks the workout did are still done', () async {
    await lift(DateTime(2026, 12, 14, 18), [(_bench, null, [(60, 10, 8), (60, 10, 8), (60, 10, 8)])]);
    await lift(DateTime(2026, 12, 15, 18), [(_bench, 55, [(61, 10, 10), (61, 9, 10), (61, 9, 10)])]);
    final s = await lift(DateTime(2026, 12, 17, 11), [
      (_bench, 55, [(62.5, 8, 10), (62.5, 8, 10), (62.5, 8, 10)]),
      (_pulldown, null, [(50, 10, 8), (50, 10, 8), (55, 10, 8)]),
    ]);
    expect(s.flags, isNotEmpty, reason: 'weight up, e1RM down, with overrides above the prescribed effort: the guardrail freezes the bench');
    final done = await DailyTaskLog(db).doneOn(DateTime(2026, 12, 17));
    expect(done, containsAll([DailyTaskKind.regions, DailyTaskKind.toFailure]));
  });

  test('even a too-heavy set (override below the range) leaves the day\'s tasks done', () async {
    await lift(DateTime(2026, 12, 17, 11), [
      (_bench, 55, [(80, 6, 10), (60, 10, 8), (60, 10, 8)]),
      (_pulldown, null, [(50, 10, 8), (50, 10, 8), (50, 10, 8)]),
    ]);
    expect(await DailyTaskLog(db).doneOn(DateTime(2026, 12, 17)), containsAll([DailyTaskKind.regions, DailyTaskKind.toFailure]));
  });

  test('a workout finished before the fix (nothing recorded) still shows its tasks: Home reads them from the history', () async {
    await lift(DateTime(2026, 12, 17, 11), [
      (_bench, 55, [(62.5, 8, 10), (62.5, 8, 10), (62.5, 8, 10)]),
      (_pulldown, null, [(50, 10, 8), (50, 10, 8), (55, 10, 8)]),
    ]);
    await db.deleteSetting(DailyTaskLog.key);
    final history = await HistoryRepository(db).load(catalog);
    expect(dailyTasksDoneOn(history, DateTime(2026, 12, 17, 20)), containsAll([DailyTaskKind.regions, DailyTaskKind.toFailure]));
    expect(dailyTasksDoneOn(history, DateTime(2026, 12, 16, 20)), isEmpty, reason: 'only that day\'s workouts');
  });

  test('a short workout does no task', () async {
    await lift(DateTime(2026, 12, 17, 11), [(_bench, null, [(60, 10, 10)]), (_pulldown, null, [(50, 10, 8)])]);
    expect(dailyTasksDoneOn(await HistoryRepository(db).load(catalog), DateTime(2026, 12, 17)), isEmpty);
  });

  test('a set logged without effort in a failure slot counts as taken to failure', () {
    SessionActivity one(LoggedSet s) => SessionActivity(date: DateTime(2026, 12, 17, 11), exercises: [
          ExerciseActivity(exerciseId: _bench, primaryRegions: const {BodyRegion.chest}, repMax: 12, sets: [s]),
        ]);
    expect(DailyTaskKind.toFailure.doneBy([one(const LoggedSet(weight: 60, reps: 8, slotRir: 0))]), isTrue);
    expect(DailyTaskKind.toFailure.doneBy([one(const LoggedSet(weight: 60, reps: 8, slotRir: 2))]), isFalse);
    expect(DailyTaskKind.toFailure.doneBy([one(const LoggedSet(weight: 60, reps: 8))]), isFalse);
  });
}
