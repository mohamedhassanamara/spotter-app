// One-off, run with the OLD library (commit 9dbf340, engine-v2): freezes a "before library v2" database so the
// library v2 migration can be tested against it after the old library assets are gone.
//
//   SNAPSHOT_OUT=<dir> LIFTOFF_CSV=~/Desktop/DOCS/liftoff_workout_data.csv flutter test test/tool/library_v2_snapshot_test.dart
//
// Writes <dir>/before_db.json (every table, the exportAllTables format) built from: the bundled routines, the Liftoff export
// (LIFTOFF_CSV, or the committed sample), app-logged sessions, a custom exercise, and per-exercise settings, rank toggles,
// media picks, pinned videos, form resets and ego freezes on exercises that the v2 library merges or renames.
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/bootstrap.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/import/data/liftoff_import_service.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/tutorials/data/media_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final out = Platform.environment['SNAPSHOT_OUT'];
  final csvPath = (Platform.environment['LIFTOFF_CSV'] ?? 'test/fixtures/liftoff_sample.csv').replaceFirst('~', Platform.environment['HOME'] ?? '~');

  test('freeze the before-library-v2 database', () async {
    final now = DateTime(2026, 12, 5, 9);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await bootstrapDatabase(db);
    final catalog0 = await ExerciseRepository(db).watchCatalog().first;
    final service = LiftoffImportService(db);
    await service.commit(await service.preview(File(csvPath).readAsStringSync(), catalog: catalog0),
        catalog: catalog0, settings: const SettingsModel(), now: DateTime(2026, 10, 12, 9));

    // A custom exercise made in the app, with history.
    final customId = await ExerciseRepository(db)
        .createCustom(name: 'Landmine Rotation Press', primaryMuscles: ['shoulders'], secondaryMuscles: ['abdominals'], equipment: 'barbell', compound: true);

    // App-logged sessions after the import: routine exercises, a pair that v2 merges, the custom one.
    final ids = <String>{for (final r in await db.select(db.routineExercises).get()) r.exerciseId};
    final logged = [
      ...ids.take(6),
      'Lying_Triceps_Press', 'EZ-Bar_Skullcrusher', // same movement, two old entries
      'Barbell_Squat', customId,
    ];
    final existing = {for (final e in await db.select(db.exercises).get()) e.id};
    for (var d = 0; d < 3; d++) {
      final start = DateTime(2026, 11, 10 + d * 7, 18);
      final sid = await db.into(db.sessions).insert(SessionsCompanion.insert(name: 'App day $d', startedAt: start, endedAt: Value(start.add(const Duration(hours: 1))), status: const Value('finished')));
      var pos = 0;
      for (final id in logged.where(existing.contains).followedBy([customId])) {
        final seId = await db.into(db.sessionExercises).insert(SessionExercisesCompanion.insert(
            sessionId: sid, exerciseId: id, position: pos++, repMin: 8, repMax: 12, targetSets: 2, restSeconds: 120));
        for (var s = 0; s < 2; s++) {
          await db.into(db.workoutSets).insert(WorkoutSetsCompanion.insert(
              sessionExerciseId: seId, position: s, weight: Value(40.0 + 2.5 * d + s), reps: Value(10 - s), completed: const Value(true),
              completedAt: Value(start.add(Duration(minutes: 5 * pos + s)))));
        }
      }
    }

    // Per-exercise state on exercises v2 renames or merges.
    final a = 'Lying_Triceps_Press', b = 'EZ-Bar_Skullcrusher', c = 'Leverage_Chest_Press', p = 'sp_pendulum_squat';
    await db.putSetting('rank_manual', jsonEncode({a: true, b: false, 'Cable_Crunch': false}));
    await db.putSetting('rank_auto_on', jsonEncode([c, p, 'Butterfly']));
    final gym = jsonDecode(await db.getSetting('gym_equipment') ?? '{}') as Map<String, dynamic>;
    gym['per_exercise'] = {c: {'start': 5, 'step': 5}, b: {'start': 2.5, 'step': 2.5}};
    gym['type_overrides'] = {p: 'plateOneSide', 'Lying_T-Bar_Row': 'plateOneSide'};
    gym['max_loads'] = {c: 120, a: 60};
    gym['plate_specs'] = {p: {'two': false, 'base': 0, 'incl': false}};
    await db.putSetting('gym_equipment', jsonEncode(gym));
    await db.putSetting(SettingsModel.kExerciseSteps, jsonEncode({c: 5, a: 2.5}));
    await db.putSetting(SettingsModel.kExercisePatterns, jsonEncode({c: 'pyramid'}));
    await db.putSetting('form_resets', jsonEncode({a: {'weight': 30, 'at': '2026-11-01T00:00:00.000'}}));
    await db.into(db.pinnedVideos).insert(PinnedVideosCompanion.insert(exerciseId: c, videoId: 'abc123xyz00', pinnedAt: now));
    await db.into(db.egoFreezes).insert(EgoFreezesCompanion.insert(exerciseId: b, startedAt: now, until: now.add(const Duration(days: 7)), baseWeight: 30, reason: 'ego'));

    final catalog = await ExerciseRepository(db).watchCatalog().first;
    await MediaRepository(db).ensureMatched(catalog, now: now);

    final dir = Directory(out!)..createSync(recursive: true);
    File('${dir.path}/before_db.json').writeAsStringSync(await db.exportAllTables());
    // ignore: avoid_print
    print('before_db: ${(await db.select(db.workoutSets).get()).length} sets, ${catalog.length} exercises, custom $customId');
  }, skip: out == null ? 'set SNAPSHOT_OUT' : false, timeout: const Timeout(Duration(minutes: 5)));
}
