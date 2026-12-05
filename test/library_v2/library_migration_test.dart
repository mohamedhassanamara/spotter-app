// Library v2 migration on a database as it was before (the committed sample built from my routines, a Liftoff history,
// customs, settings, overrides and toggles; and the gitignored real one from my Liftoff export when present): nothing lost.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/gym.dart';
import 'package:spotter/features/gamification/data/streak_service.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/library/data/library_installer.dart';
import 'package:spotter/features/library/domain/exercise_info.dart';
import 'package:spotter/features/library/domain/v2/library_meta.dart';
import 'package:spotter/features/program/data/program_repository.dart';
import 'package:spotter/features/program/domain/program_videos.dart';
import 'package:spotter/features/workout/data/history_repository.dart';
import 'package:spotter/features/workout/data/routine_repository.dart';

/// A fresh database (current schema) holding exactly the snapshot's rows.
Future<AppDatabase> restore(Map<String, dynamic> snapshot, {required List<String> exports}) async {
  final db = AppDatabase(NativeDatabase.memory(), saveExport: (label, json) async => exports.add(label));
  await db.customSelect('SELECT 1').get(); // creates the schema
  await db.customStatement('PRAGMA foreign_keys = OFF');
  final tables = snapshot['tables'] as Map<String, dynamic>;
  await db.transaction(() async {
    for (final t in tables.entries) {
      await db.customStatement('DELETE FROM "${t.key}"');
      for (final row in (t.value as List).cast<Map<String, dynamic>>()) {
        final cols = row.keys.toList();
        await db.customInsert(
          'INSERT INTO "${t.key}" (${cols.map((c) => '"$c"').join(', ')}) VALUES (${List.filled(cols.length, '?').join(', ')})',
          variables: [for (final c in cols) Variable(row[c])],
        );
      }
    }
  });
  return db;
}

/// What must not change.
class Metrics {
  Metrics({
    required this.setCount,
    required this.volumeByDay,
    required this.streak,
    required this.longest,
    required this.bestE1rm,
    required this.setsByExercise,
    required this.videos,
    required this.routineRows,
  });
  final int setCount;
  final Map<String, double> volumeByDay;
  final int streak;
  final int longest;
  final Map<String, double> bestE1rm;
  final Map<String, int> setsByExercise;
  final Map<String, String> videos;
  final int routineRows;
}

Future<Metrics> measure(AppDatabase db, DateTime now) async {
  final catalog = await ExerciseRepository(db).watchCatalog().first;
  final history = await HistoryRepository(db).load(catalog);
  final setCount = (await db.customSelect('SELECT COUNT(*) AS n FROM workout_sets').getSingle()).read<int>('n');
  final volume = <String, double>{};
  for (final r in await db.customSelect('''
      SELECT date(s.started_at, 'unixepoch', 'localtime') AS d, SUM(w.weight * w.reps) AS v
      FROM workout_sets w JOIN session_exercises se ON se.id = w.session_exercise_id JOIN sessions s ON s.id = se.session_id
      WHERE w.completed = 1 AND w.is_warmup = 0 GROUP BY d''').get()) {
    volume[r.read<String>('d')] = r.read<double>('v');
  }
  final bySet = <String, int>{};
  for (final r in await db.customSelect('''
      SELECT se.exercise_id AS id, COUNT(*) AS n FROM workout_sets w JOIN session_exercises se ON se.id = w.session_exercise_id
      GROUP BY se.exercise_id''').get()) {
    bySet[r.read<String>('id')] = r.read<int>('n');
  }
  final streak = await StreakService(db).compute(history, now);
  final routines = await RoutineRepository(db).watchRoutines().first;
  final videos = programVideos(
    program: await ProgramRepository.load(),
    catalog: catalog,
    rows: [
      for (final r in routines)
        for (final e in r.exercises)
          RoutineVideoRow(
            exerciseId: e.exerciseId,
            name: e.displayName ?? catalog[e.exerciseId]?.name ?? e.exerciseId,
            relation: e.programRelation,
            programExercise: e.programExercise,
            slotIds: decodeSlots(e.programSlots),
          ),
    ],
  );
  final routineIds = {for (final r in routines) ...r.exercises.map((e) => e.exerciseId)};
  return Metrics(
    setCount: setCount,
    volumeByDay: volume,
    streak: streak.days,
    longest: streak.longestDays,
    bestE1rm: history.bestValidE1rm(),
    setsByExercise: bySet,
    videos: {for (final e in videos.entries) if (routineIds.contains(e.key)) e.key: e.value.programName},
    routineRows: routines.fold(0, (a, r) => a + r.exercises.length),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final snapshots = {
    'sample': 'test/fixtures/library_v2/sample/before_db.json',
    'real': 'test/fixtures/private/before_real_db.json',
  };
  final idMap = parseIdMap(File(LibraryMeta.idMapPath).readAsStringSync());
  String newId(String old) => idMap[old] ?? old;

  for (final s in snapshots.entries) {
    test('${s.key} database: same sets, volume per day, streak, PRs and Jeff videos before and after; every reference valid',
        () async {
      final json = jsonDecode(File(s.value).readAsStringSync()) as Map<String, dynamic>;
      final exports = <String>[];
      final db = await restore(json, exports: exports);
      addTearDown(db.close);
      final now = DateTime(2026, 12, 5, 12);
      await ExerciseRepository.loadLibraryMeta(db, force: true);
      final beforeIds = {for (final r in await db.select(db.exercises).get()) r.id};
      final beforeCustoms = {for (final r in await db.select(db.exercises).get()) if (r.isCustom) r.id};
      final beforeSessionNames = {
        for (final r in await db.customSelect('SELECT se.id AS id, COALESCE(se.display_name, e.name) AS n FROM session_exercises se JOIN exercises e ON e.id = se.exercise_id').get())
          r.read<int>('id'): r.read<String>('n'),
      };
      final danglingBefore = {
        for (final r in await db.customSelect('SELECT DISTINCT exercise_id AS id FROM edb_v2_maps WHERE exercise_id NOT IN (SELECT id FROM exercises)').get())
          r.read<String>('id'),
      };
      final beforeExerciseOf = {
        for (final r in await db.customSelect('SELECT id, exercise_id FROM session_exercises').get()) r.read<int>('id'): r.read<String>('exercise_id'),
      };
      final beforeSets = await db.customSelect('SELECT * FROM workout_sets ORDER BY id').get();
      final before = await measure(db, now);
      final beforeSettings = {for (final r in await db.select(db.appSettings).get()) r.key: r.value};

      final result = (await ExerciseRepository(db).ensureSeeded())!;
      expect(result.backupWritten, isTrue, reason: 'a full export first');
      expect(exports, ['library-v2']);
      final after = await measure(db, now);

      // History values never change: every set row is identical, only exercise ids moved.
      final afterSets = await db.customSelect('SELECT * FROM workout_sets ORDER BY id').get();
      expect(afterSets.map((r) => r.data), beforeSets.map((r) => r.data));
      expect(after.setCount, before.setCount);
      expect(after.volumeByDay, before.volumeByDay);
      expect(after.streak, before.streak);
      expect(after.longest, before.longest);
      expect(after.routineRows, before.routineRows);

      // Sets per exercise follow the id map (merged histories add up).
      final expectedSets = <String, int>{};
      for (final e in before.setsByExercise.entries) {
        expectedSets[newId(e.key)] = (expectedSets[newId(e.key)] ?? 0) + e.value;
      }
      expect(after.setsByExercise, expectedSets);

      // PRs: the best e1RM of each exercise is the same under its v2 id (the max of merged histories).
      final expectedPr = <String, double>{};
      for (final e in before.bestE1rm.entries) {
        expectedPr[newId(e.key)] = math.max(expectedPr[newId(e.key)] ?? 0, e.value);
      }
      expect(after.bestE1rm.keys.toSet(), expectedPr.keys.toSet());
      for (final e in expectedPr.entries) {
        expect(after.bestE1rm[e.key], closeTo(e.value, 1e-9), reason: 'PR of ${e.key}');
      }

      // Jeff videos stay on every routine exercise that had one.
      for (final v in before.videos.entries) {
        expect(after.videos[newId(v.key)], v.value, reason: 'Jeff video for ${v.key}');
      }

      // What the logs called it stays for every moved row (the old name is kept on the row).
      final afterSessionNames = {
        for (final r in await db.customSelect('SELECT se.id AS id, COALESCE(se.display_name, e.name) AS n FROM session_exercises se JOIN exercises e ON e.id = se.exercise_id').get())
          r.read<int>('id'): r.read<String>('n'),
      };
      expect(afterSessionNames.keys.toSet(), beforeSessionNames.keys.toSet(), reason: 'no session exercise lost');
      for (final e in beforeSessionNames.entries) {
        if (idMap.containsKey(beforeExerciseOf[e.key])) expect(afterSessionNames[e.key], e.value, reason: 'session exercise ${e.key}');
      }

      // Every reference points at an exercise that exists.
      final ids = {for (final r in await db.select(db.exercises).get()) r.id};
      for (final table in ['session_exercises', 'routine_exercises', 'ego_freezes', 'pinned_videos', 'edb_v2_maps']) {
        for (final r in await db.customSelect('SELECT DISTINCT exercise_id AS id FROM $table').get()) {
          final id = r.read<String>('id');
          // edb_v2_maps is seeded from an asset for Liftoff customs that may never have been imported (dangling before, too).
          if (danglingBefore.contains(id)) continue;
          expect(ids, contains(id), reason: '$table → $id');
        }
      }
      // Customs stay custom; old library exercises with data and no faithful v2 entry became custom (with their history).
      final customs = {for (final r in await db.select(db.exercises).get()) if (r.isCustom) r.id};
      for (final id in beforeCustoms) {
        expect(customs.contains(id) || idMap.containsKey(id) || LibraryMeta.of(id) != null, isTrue, reason: 'custom $id kept or matched');
      }
      for (final c in result.toCustom) {
        expect(customs, contains(c.id));
        expect(LibraryMeta.of(c.id), isNull);
      }
      // Ids that disappeared were either remapped or had no data.
      for (final id in beforeIds.difference(ids)) {
        expect(idMap.containsKey(id) || !before.setsByExercise.containsKey(id), isTrue, reason: '$id lost history');
      }

      // Settings keyed by exercise follow the id map; nothing keyed by a removed id.
      final settings = {for (final r in await db.select(db.appSettings).get()) r.key: r.value};
      Set<String> keysOf(String? raw) {
        if (raw == null || raw.isEmpty) return {};
        final v = jsonDecode(raw);
        return {for (final k in v is Map ? v.keys : v as List) '$k'};
      }

      for (final key in LibraryInstaller.exerciseKeyedSettings) {
        expect(keysOf(settings[key]), {for (final k in keysOf(beforeSettings[key])) newId(k)}, reason: key);
      }
      final gymBefore = jsonDecode(beforeSettings[GymEquipment.key] ?? '{}') as Map<String, dynamic>;
      final gymAfter = jsonDecode(settings[GymEquipment.key] ?? '{}') as Map<String, dynamic>;
      for (final k in LibraryInstaller.gymExerciseMaps) {
        final b = ((gymBefore[k] as Map<String, dynamic>?) ?? const {});
        final a = ((gymAfter[k] as Map<String, dynamic>?) ?? const {});
        expect(a.keys.toSet(), {for (final id in b.keys) newId(id)}, reason: 'gym $k');
        for (final e in b.entries) {
          if (!idMap.containsKey(e.key) || !b.containsKey(newId(e.key))) expect(a[newId(e.key)], e.value, reason: 'gym $k ${e.key}');
        }
      }

      // Idempotent: a second start changes nothing.
      expect(await ExerciseRepository(db).ensureSeeded(), isNull);
      final again = await measure(db, now);
      expect(again.setCount, after.setCount);
      expect(again.bestE1rm, after.bestE1rm);
    }, skip: File(s.value).existsSync() ? false : 'no ${s.key} snapshot', timeout: const Timeout(Duration(minutes: 3)));
  }

  test('fresh install: the library and the customs my routines need, no backup', () async {
    final exports = <String>[];
    final db = AppDatabase(NativeDatabase.memory(), saveExport: (label, json) async => exports.add(label));
    addTearDown(db.close);
    await ExerciseRepository.loadLibraryMeta(db, force: true);
    final r = (await ExerciseRepository(db).ensureSeeded())!;
    expect(r.backupWritten, isFalse);
    expect(exports, isEmpty);
    await ProgramRepository.ensureMyRoutinesInstalled(db);
    final ids = {for (final e in await db.select(db.exercises).get()) e.id};
    for (final row in await db.select(db.routineExercises).get()) {
      expect(ids, contains(row.exerciseId));
    }
    final catalog = await ExerciseRepository(db).watchCatalog().first;
    expect(catalog.values.where((ExerciseInfo e) => !e.isCustom).length, LibraryMeta.items.length);
    expect(catalog.values.where((e) => e.isCustom).length, LibraryMeta.customs.length);
  });
}
