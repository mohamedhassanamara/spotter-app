// Updating an existing phone: the version before installed its routines from a program this version no longer carries. They must all still
// be there, unchanged, and start the very same workouts (sets, rep ranges, effort, warm-ups), and so must the person's own ones.
import 'dart:io';

import 'package:drift/drift.dart' show Variable, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/bootstrap.dart';
import 'package:spotter/core/content.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/equipment.dart';
import 'package:spotter/core/domain/history.dart';
import 'package:spotter/core/domain/training.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/coach/data/coach_context.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/program/data/program_repository.dart';
import 'package:spotter/features/program/data/starter_plan_installer.dart';
import 'package:spotter/features/program/domain/program.dart';
import 'package:spotter/features/program/domain/starter_plans.dart';
import 'package:spotter/features/workout/data/history_repository.dart';
import 'package:spotter/features/workout/data/routine_repository.dart';
import 'package:spotter/features/workout/data/session_repository.dart';

import '../support/library_ids.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final owner = Content.ownerFile;
  final now = DateTime(2026, 12, 20, 18);
  CoachContext coachWith(TrainingHistory h) => CoachContext(history: h, readiness: null, overloaded: const {}, freezes: const {}, increments: Increments.defaults, now: now);
  final coach = coachWith(TrainingHistory.empty);

  setUp(ProgramRepository.forget);
  tearDown(() {
    Content.ownerFile = owner;
    ProgramRepository.forget();
  });

  /// What Start makes of every routine, without the ids and moments that differ each time.
  Future<Map<String, List<String>>> workouts(AppDatabase db, Program program) async {
    final catalog = await ExerciseRepository(db).watchCatalog().first, sessions = SessionRepository(db);
    final coach = coachWith(await HistoryRepository(db).load(catalog));
    return {
      for (final r in await RoutineRepository(db).watchRoutines().first)
        r.routine.name: [
          for (final e in (await sessions.plan(name: r.routine.name, coach: coach, catalog: catalog, routine: r, program: program)).exercises)
            '${e.row.exerciseId} rest ${e.row.restSeconds} group ${e.row.supersetGroup != null} ${[
              for (final s in e.sets) '${s.isWarmup ? 'W' : ''}${s.weight}x${s.reps} [${s.targetRepMin}-${s.targetRepMax}] rir ${s.targetRir}',
            ].join(', ')}',
        ],
    };
  }

  Future<List<Map<String, Object?>>> rows(AppDatabase db, String table) async =>
      [for (final r in await db.customSelect('SELECT * FROM $table ORDER BY id').get()) {...r.data}..remove('warmup_sets')];

  for (final trained in [true, false]) {
    test('an update keeps every routine and the workouts it starts (${trained ? 'trained with' : 'never started'})', () async {
      final dir = Directory.systemTemp.createTempSync('spotter_update');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/spotter.sqlite');

      // ---- the version before
      var db = AppDatabase(NativeDatabase(file));
      await bootstrapDatabase(db);
      final program = await ProgramRepository.load();
      expect(program.days, isNotEmpty);
      final catalog = await ExerciseRepository(db).watchCatalog().first, routines = RoutineRepository(db), sessions = SessionRepository(db);
      if (trained) {
        for (var week = 2; week > 0; week--) {
          for (final r in await routines.watchRoutines().first) {
            final id = await sessions.start(name: r.routine.name, coach: coachWith(await HistoryRepository(db).load(catalog)), catalog: catalog, routine: r, program: program);
            await db.customUpdate('UPDATE workout_sets SET weight = 40 + 5 * ((SELECT position * 7 + routine_exercise_id * 3 FROM session_exercises e WHERE e.id = session_exercise_id) % 13), reps = target_rep_max, rpe = 10, completed = 1, completed_at = 1 '
                'WHERE is_warmup = 0 AND session_exercise_id IN (SELECT id FROM session_exercises WHERE session_id = ?)', variables: [Variable(id)]);
            await db.customUpdate("UPDATE sessions SET status = 'finished', started_at = ?, ended_at = ? WHERE id = ?", variables: [
              Variable(now.subtract(Duration(days: 7 * week))), Variable(now.subtract(Duration(days: 7 * week, hours: -1))), Variable(id),
            ]);
          }
        }
      }
      // The person's own: an edited row and a routine made by hand.
      final first = (await routines.watchRoutines().first).first.exercises.first;
      await routines.setProgramOverrides(first.id, range: const RepRange(5, 9), targetSets: 4, restSeconds: 200);
      final mine = await routines.create('My own');
      await routines.addExercise(mine, catalog[v2('Barbell_Curl')]!, const SettingsModel());
      final before = await workouts(db, program);
      final routinesBefore = await rows(db, 'routines'), rowsBefore = await rows(db, 'routine_exercises'), setsBefore = await rows(db, 'workout_sets');
      // The database as that version left it on the disk.
      for (final c in ['warmup_sets', 'set_targets', 'alternatives']) {
        await db.customStatement('ALTER TABLE routine_exercises DROP COLUMN $c');
      }
      for (final c in ['plan_id', 'plan_key', 'plan_week', 'intensity', 'planned_json', 'completion_pct', 'in_zone_pct', 'above_zone_pct', 'heart_points', 'health_synced']) {
        await db.customStatement('ALTER TABLE imported_sessions DROP COLUMN $c');
      }
      for (final c in ['full_weight', 'full_reps', 'full_rir']) {
        await db.customStatement('ALTER TABLE workout_sets DROP COLUMN $c');
      }
      await db.customStatement('ALTER TABLE exercises ADD COLUMN edb_v1_id TEXT');
      await db.customStatement('PRAGMA user_version = 17');
      await db.close();

      // ---- this version, as people get it: no program in the bundle
      Content.ownerFile = null;
      ProgramRepository.forget();
      var backups = 0;
      db = AppDatabase(NativeDatabase(file), backup: (from, json) async => backups++);
      await bootstrapDatabase(db);
      expect(backups, 1, reason: 'a full copy is written before the database changes');
      expect(await rows(db, 'routines'), routinesBefore);
      expect(await rows(db, 'routine_exercises'), rowsBefore);
      expect(await rows(db, 'workout_sets'), setsBefore);
      final kept = await ProgramRepository(db).current();
      final after = await workouts(db, kept);
      expect(after.keys, before.keys);
      if (trained) {
        expect(before['Upper']!.first, contains('W'), reason: 'with warm-ups');
        expect(after, before);
      } else {
        // Nothing done with them yet: all exercises and sets are there; only a second rep range within one exercise is not known.
        for (final name in before.keys) {
          expect(after[name]!.length, before[name]!.length);
          for (var i = 0; i < before[name]!.length; i++) {
            expect(after[name]![i].split(' ').first, before[name]![i].split(' ').first);
            int working(String x) => RegExp(r'(, |rue |lse )\d').allMatches(x).length;
            expect(working(after[name]![i]), working(before[name]![i]));
          }
        }
      }

      // Starting for real works, and the next launch changes nothing more.
      final r = (await RoutineRepository(db).watchRoutines().first).first;
      await SessionRepository(db).start(name: 'x', coach: coach, catalog: await ExerciseRepository(db).watchCatalog().first, routine: r, program: kept);
      await bootstrapDatabase(db);
      expect(await rows(db, 'routine_exercises'), rowsBefore);
      await db.close();
    });
  }

  test('a phone that starts with this version: no routines of anyone, and a plan with its warm-ups', () async {
    Content.ownerFile = null;
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await bootstrapDatabase(db);
    expect(await db.select(db.routines).get(), isEmpty);
    await StarterPlanInstaller(db).install(StarterPlan.upperLower, now: now);
    final catalog = await ExerciseRepository(db).watchCatalog().first, r = (await RoutineRepository(db).watchRoutines().first).first;
    final program = await ProgramRepository(db).current();

    // The first time, before any weight is known: one light set on the lifts that get warm-ups.
    final first = await SessionRepository(db).plan(name: 'Upper A', coach: coach, catalog: catalog, routine: r, program: program);
    int warm(ActiveExercise e) => e.sets.where((s) => s.isWarmup).length;
    expect(first.exercises.map(warm), [1, 1, 1, 1, 0, 0]);
    expect(first.exercises.first.row.displayName, 'Bench Press');

    // Once there is a weight to work up to: lighter to heavier, all below it, then the working sets as planned.
    final id = await SessionRepository(db).start(name: 'Upper A', coach: coach, catalog: catalog, routine: r, program: program);
    await db.customUpdate('UPDATE workout_sets SET weight = 80, reps = 7, rpe = 8, completed = 1, completed_at = 1 WHERE is_warmup = 0 '
        'AND session_exercise_id = (SELECT MIN(id) FROM session_exercises)');
    await db.customUpdate("UPDATE sessions SET status = 'finished', started_at = started_at - 259200, ended_at = started_at - 255600 WHERE id = ?", variables: [Variable(id)]);
    final known = coachWith(await HistoryRepository(db).load(catalog));
    final next = await SessionRepository(db).plan(name: 'Upper A', coach: known, catalog: catalog, routine: r, program: program);
    final sets = next.exercises.first.sets, warmups = sets.takeWhile((s) => s.isWarmup).toList(), working = sets.skip(warmups.length).toList();
    expect(warmups, hasLength(3));
    expect(working.where((s) => !s.isWarmup), hasLength(3));
    expect([for (var i = 1; i < 3; i++) warmups[i].weight > warmups[i - 1].weight], everyElement(isTrue));
    expect(warmups.last.weight, lessThan(working.first.weight));
    expect(await db.select(db.sessions).get(), hasLength(1), reason: 'a plan leaves nothing behind');
  });
}
