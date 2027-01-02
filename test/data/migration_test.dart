import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions, OrderingTerm;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';

import '../generated_migrations/schema.dart';
import '../generated_migrations/schema_v1.dart' as v1;
import '../generated_migrations/schema_v2.dart' as v2;
import '../generated_migrations/schema_v3.dart' as v3;
import '../generated_migrations/schema_v4.dart' as v4;
import '../generated_migrations/schema_v6.dart' as v6;
import '../generated_migrations/schema_v12.dart' as v12;
import '../generated_migrations/schema_v14.dart' as v14;
import '../generated_migrations/schema_v15.dart' as v15;
import '../generated_migrations/schema_v16.dart' as v16;
import '../generated_migrations/schema_v18.dart' as v18;
import '../generated_migrations/schema_v19.dart' as v19;
import '../generated_migrations/schema_v20.dart' as v20;
import '../generated_migrations/schema_v21.dart' as v21;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  test('v1 → current keeps existing data', () async {
    final schema = await verifier.schemaAt(1);
    final old = v1.DatabaseAtV1(schema.newConnection());
    await old.customStatement(
      "INSERT INTO sessions (name, started_at, status) VALUES ('Push A', 1760000000, 'finished')",
    );
    await old.customStatement("INSERT INTO app_settings (key, value) VALUES ('weekly_goal', '5')");
    await old.close();

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 22);
    expect((await db.select(db.sessions).get()).single.name, 'Push A');
    expect(await db.getSetting('weekly_goal'), '5');
    expect(await db.select(db.pinnedVideos).get(), isEmpty);
    await db.close();
  });
  test('v2 → v3 adds program/prescription columns, keeps data', () async {
    final schema = await verifier.schemaAt(2);
    final old = v2.DatabaseAtV2(schema.newConnection());
    await old.customStatement("INSERT INTO routines (name, position, created_at) VALUES ('Push A', 0, 1760000000)");
    await old.close();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 22);
    final r = (await db.select(db.routines).get()).single;
    expect(r.name, 'Push A');
    expect(r.programDay, isNull);
    await db.close();
  });

  test('v3 → v4 marks existing sessions as app sessions and allows one import per external id', () async {
    final schema = await verifier.schemaAt(3);
    final old = v3.DatabaseAtV3(schema.newConnection());
    await old.customStatement("INSERT INTO sessions (name, started_at, status) VALUES ('Upper', 1760000000, 'finished')");
    await old.close();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 22);
    final s = (await db.select(db.sessions).get()).single;
    expect(s.source, 'app');
    expect(s.externalId, isNull);
    Future<void> insert() => db.customStatement(
        "INSERT INTO sessions (name, started_at, status, source, external_id) VALUES ('L', 1, 'finished', 'liftoff', '2026-06-12 08:44:09')");
    await insert();
    await expectLater(insert(), throwsA(anything));
    await db.close();
  });

  test('v4 → v5 adds set types, per-exercise rest toggle and superset groups, keeps data', () async {
    final schema = await verifier.schemaAt(4);
    final old = v4.DatabaseAtV4(schema.newConnection());
    await old.customStatement("INSERT INTO sessions (id, name, started_at, status) VALUES (1, 'Push', 1760000000, 'active')");
    await old.customStatement("INSERT INTO exercises (id, name) VALUES ('X', 'X')");
    await old.customStatement(
        "INSERT INTO session_exercises (id, session_id, exercise_id, position, rep_min, rep_max, target_sets, rest_seconds) VALUES (1, 1, 'X', 0, 6, 8, 2, 120)");
    await old.customStatement('INSERT INTO workout_sets (session_exercise_id, position, weight, reps) VALUES (1, 0, 60, 8)');
    await old.close();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 22);
    final e = (await db.select(db.sessionExercises).get()).single;
    expect(e.restEnabled, isTrue);
    expect(e.supersetGroup, isNull);
    expect((await db.select(db.workoutSets).get()).single.setType, isNull);
    await db.close();
  });

  test('v5 → current opens', () async {
    final schema = await verifier.schemaAt(5);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 22);
    await db.close();
  });

  test('v6 → v7 + the merged library: existing exercise ids and history stay put', () async {
    final schema = await verifier.schemaAt(6);
    final old = v6.DatabaseAtV6(schema.newConnection());
    await old.customStatement("INSERT INTO exercises (id, name, is_favorite) VALUES ('Barbell_Bench_Press_-_Medium_Grip', 'Barbell Bench Press - Medium Grip', 1)");
    await old.customStatement("INSERT INTO sessions (id, name, started_at, status) VALUES (1, 'Push', 1760000000, 'finished')");
    await old.customStatement(
        "INSERT INTO session_exercises (id, session_id, exercise_id, position, rep_min, rep_max, target_sets, rest_seconds) VALUES (1, 1, 'Barbell_Bench_Press_-_Medium_Grip', 0, 6, 8, 2, 120)");
    await old.customStatement("INSERT INTO app_settings (key, value) VALUES ('exercise_dataset_version', '3')");
    await old.close();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 22);
    await ExerciseRepository(db).ensureSeeded();
    final bench = await (db.select(db.exercises)..where((t) => t.id.equals('Barbell_Bench_Press_-_Medium_Grip'))).getSingle();
    expect(bench.isFavorite, isTrue, reason: 'favorites survive the reseed');
    expect(bench.source, 'library', reason: 'the exercise I use keeps its id and is a library v2 entry');
    expect((await db.select(db.sessionExercises).get()).single.exerciseId, 'Barbell_Bench_Press_-_Medium_Grip');
    final all = await db.select(db.exercises).get();
    final library = ((jsonDecode(File('assets/library/library.json').readAsStringSync()) as Map<String, dynamic>)['exercises'] as List).length;
    expect(all.where((e) => e.source == 'library').length, library, reason: 'the whole v2 library is installed');
    expect(all.where((e) => e.id.startsWith('edbv1_')), isNotEmpty);
    await db.close();
  });

  test('v7 → v8 adds routine overrides, routine supersets and the session→routine link', () async {
    final schema = await verifier.schemaAt(7);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 22);
    await db.close();
  });

  test('v8 → v9 adds the partials flag (false for existing sets)', () async {
    final schema = await verifier.schemaAt(8);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 22);
    await db.close();
  });

  test('v9 → v10 adds daily food energy and protein', () async {
    final schema = await verifier.schemaAt(9);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 22);
    await db.close();
  });

  test('v10 → v11 adds the set plan-adjustment columns', () async {
    final schema = await verifier.schemaAt(10);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 22);
    await db.close();
  });

  test('v11 → v12 adds the actual rest taken per set (null for existing sets)', () async {
    final schema = await verifier.schemaAt(11);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 22);
    await db.close();
  });

  test('v12 → v14 keeps lifting data (a v12 install never had cardio sessions)', () async {
    final schema = await verifier.schemaAt(12);
    final old = v12.DatabaseAtV12(schema.newConnection());
    await old.customStatement("INSERT INTO sessions (name, started_at, status) VALUES ('Push A', 1760000000, 'finished')");
    await old.close();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 22);
    expect((await db.select(db.sessions).get()).single.name, 'Push A');
    expect(await db.select(db.importedSessions).get(), isEmpty, reason: 'a v12 install never had cardio data');
    await db.close();
  });

  test('v1 → v15 in one go', () async {
    final schema = await verifier.schemaAt(1);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 22);
    await db.close();
  });

  test('v14 → v15 adds the empty store tables (wallet, purchases, boosts, shields, rewards) and keeps data', () async {
    final schema = await verifier.schemaAt(14);
    final old = v14.DatabaseAtV14(schema.newConnection());
    await old.customStatement("INSERT INTO sessions (name, started_at, status) VALUES ('Push A', 1760000000, 'finished')");
    await old.close();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 22);
    expect((await db.select(db.sessions).get()).single.name, 'Push A');
    expect(await db.select(db.creditLedger).get(), isEmpty);
    expect(await db.select(db.ownedItems).get(), isEmpty);
    expect(await db.select(db.xpBoosts).get(), isEmpty);
    expect(await db.select(db.streakShields).get(), isEmpty);
    expect(await db.select(db.realRewards).get(), isEmpty);
    expect(await db.select(db.rewardRedemptions).get(), isEmpty);
    // The idempotency index came with the migration: the same source event cannot be paid twice.
    Future<void> earn() => db.customStatement(
        "INSERT INTO credit_ledger (at, amount, kind, reason, source_event_id, generation, note) VALUES (1760000000, 20, 'earn', 'workout', 'workout:1', 0, '')");
    await earn();
    await expectLater(earn(), throwsA(anything));
    await db.close();
  });

  test('v15 → v16 adds the empty reward-claims and inventory tables and keeps the wallet', () async {
    final schema = await verifier.schemaAt(15);
    final old = v15.DatabaseAtV15(schema.newConnection());
    await old.customStatement(
        "INSERT INTO credit_ledger (at, amount, kind, reason, source_event_id, generation, note) VALUES (1760000000, 20, 'earn', 'workout', 'workout:1', 0, '')");
    await old.close();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 22);
    expect((await db.select(db.creditLedger).get()).single.amount, 20);
    expect(await db.select(db.rewardClaims).get(), isEmpty);
    expect(await db.select(db.inventoryItems).get(), isEmpty);
    await db.close();
  });

  test('v16 → v17 turns the 24-hour boosts into workout boosts: held ones renamed, a running one keeps going, ended ones closed', () async {
    final now = DateTime.now();
    int sec(DateTime d) => d.millisecondsSinceEpoch ~/ 1000;
    final schema = await verifier.schemaAt(16);
    final old = v16.DatabaseAtV16(schema.newConnection());
    for (final (id, used) in [('boost:x2_24h', null), ('boost:x3_24h', null), ('boost:x3_24h', sec(now.subtract(const Duration(days: 3)))), ('boost:x15_3w', null), ('shield', null)]) {
      await old.customStatement('INSERT INTO inventory_items (item_id, source, acquired_at, used_at) VALUES (?, ?, ?, ?)', [id, 'level:20', sec(now) - 86400 * 5, used]);
    }
    // Running: started 2 h ago, already boosted one workout. Ended: two days ago. A workout boost: untouched.
    final started = now.subtract(const Duration(hours: 2));
    await old.customStatement('INSERT INTO xp_boosts (id, item_id, multiplier, started_at, expires_at, workouts_left) VALUES (1, ?, 2, ?, ?, NULL)',
        ['boost:x2_24h', sec(started), sec(started.add(const Duration(hours: 24)))]);
    await old.customStatement('INSERT INTO xp_boosts (id, item_id, multiplier, started_at, expires_at, workouts_left) VALUES (2, ?, 3, ?, ?, NULL)',
        ['boost:x3_24h', sec(now) - 86400 * 3, sec(now) - 86400 * 2]);
    await old.customStatement('INSERT INTO xp_boosts (id, item_id, multiplier, started_at, expires_at, workouts_left) VALUES (3, ?, 1.5, ?, NULL, 0)',
        ['boost:x15_3w', sec(now) - 86400 * 9]);
    await old.customStatement("INSERT INTO xp_events (at, amount, reason, session_id) VALUES (?, 120, 'boost', 7)", [sec(started) + 1800]);
    await old.customStatement("INSERT INTO xp_events (at, amount, reason, session_id) VALUES (?, 300, 'boost', 4)", [sec(now) - 86400 * 3 + 60]);
    await old.close();

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 22);
    Future<void> check() async {
      final inv = await (db.select(db.inventoryItems)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
      expect(inv.map((i) => i.itemId), ['boost:x2_2w', 'boost:x3_2w', 'boost:x3_2w', 'boost:x15_3w', 'shield']);
      expect(inv.where((i) => i.usedAt == null).length, 4, reason: 'nothing held is lost or used up');
      final b = {for (final r in await db.select(db.xpBoosts).get()) r.id: r};
      expect((b[1]!.itemId, b[1]!.workoutsLeft, b[1]!.expiresAt), ('boost:x2_2w', 1, null), reason: '2 workouts, 1 already boosted');
      expect((b[2]!.itemId, b[2]!.workoutsLeft), ('boost:x3_2w', 0));
      expect(b[2]!.expiresAt, isNotNull, reason: 'kept for the history');
      expect((b[3]!.itemId, b[3]!.workoutsLeft, b[3]!.expiresAt), ('boost:x15_3w', 0, null));
    }

    await check();
    await db.convertTimedBoosts(now.add(const Duration(minutes: 1)));
    await check();
    await db.close();
  });

  test('v18 → v19: imported cardio sessions stay as they are, and are not taken for sessions of a plan or saved to Health again', () async {
    final schema = await verifier.schemaAt(18);
    final old = v18.DatabaseAtV18(schema.newConnection());
    await old.customStatement("INSERT INTO imported_sessions (health_workout_id, activity_type, title, started_at, ended_at, duration_sec, avg_hr, zone_seconds_json, xp_earned, imported_at, origin) "
        "VALUES ('hk-1', 'running', 'Running', 1790000000, 1790001800, 1800, 141, '{\"2\":1500}', 210, 1790002000, 'health')");
    await old.close();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 22);
    final r = (await db.select(db.importedSessions).get()).single;
    expect((r.healthWorkoutId, r.durationSec, r.avgHr, r.xpEarned, r.origin), ('hk-1', 1800, 141, 210, 'health'));
    expect((r.planId, r.planKey, r.plannedJson, r.completionPct, r.heartPoints), (null, null, null, null, null));
    expect(r.healthSynced, isTrue);
    await db.close();
  });

  test('v19 → v20: routines stay as they are, with room for sets of their own and replacements', () async {
    final schema = await verifier.schemaAt(19);
    final old = v19.DatabaseAtV19(schema.newConnection());
    await old.customStatement("INSERT INTO routines (id, name, position, created_at) VALUES (1, 'Push', 0, 1790000000)");
    await old.customStatement("INSERT INTO exercises (id, name, primary_muscles, secondary_muscles, instructions, images) VALUES ('x', 'X', '[]', '[]', '[]', '[]')");
    await old.customStatement("INSERT INTO routine_exercises (id, routine_id, exercise_id, position, rep_min, rep_max, target_sets, rest_seconds, target_rir, warmup_sets) "
        "VALUES (3, 1, 'x', 0, 6, 8, 3, 180, 1, 2)");
    await old.close();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 22);
    final r = (await db.select(db.routineExercises).get()).single;
    expect((r.id, r.repMin, r.repMax, r.targetSets, r.restSeconds, r.targetRir, r.warmupSets), (3, 6, 8, 3, 180, 1, 2));
    expect((r.setTargets, r.alternatives), (null, null));
    await db.close();
  });

  test('v20 → v21: the links to other people\'s pictures go; exercises, favorites, history and sets stay', () async {
    final schema = await verifier.schemaAt(20);
    final old = v20.DatabaseAtV20(schema.newConnection());
    await old.customStatement("INSERT INTO exercises (id, name, is_favorite, notes, edb_v1_id) VALUES ('edbv1_x', 'X', 1, 'seat 4', 'x')");
    await old.customStatement("INSERT INTO sessions (id, name, started_at, status) VALUES (1, 'Push', 1790000000, 'finished')");
    await old.customStatement(
        "INSERT INTO session_exercises (id, session_id, exercise_id, position, rep_min, rep_max, target_sets, rest_seconds) VALUES (1, 1, 'edbv1_x', 0, 6, 8, 2, 120)");
    await old.customStatement('INSERT INTO workout_sets (session_exercise_id, position, weight, reps) VALUES (1, 0, 60, 8)');
    await old.customStatement("INSERT INTO media_matches (exercise_id, edb_id, gif_url, updated_at) VALUES ('edbv1_x', 'x', 'https://example.test/x.gif', 1790000000)");
    await old.customStatement("INSERT INTO edb_v2_maps (exercise_id, status, updated_at) VALUES ('edbv1_x', 'confirmed', 1790000000)");
    await old.close();
    final backups = <int>[];
    final db = AppDatabase(schema.newConnection(), backup: (from, json) async => backups.add(from));
    await verifier.migrateAndValidate(db, 22);
    final e = (await db.select(db.exercises).get()).single;
    expect((e.id, e.name, e.isFavorite, e.notes), ('edbv1_x', 'X', true, 'seat 4'));
    expect((await db.select(db.sessionExercises).get()).single.exerciseId, 'edbv1_x');
    final set = (await db.select(db.workoutSets).get()).single;
    expect((set.weight, set.reps), (60, 8));
    expect(backups, [20], reason: 'a full export first');
    await db.close();
  });

  test('v21 → v22: lighter days; every set logged before stays as it was and is no lighter set', () async {
    final schema = await verifier.schemaAt(21);
    final old = v21.DatabaseAtV21(schema.newConnection());
    await old.customStatement("INSERT INTO exercises (id, name) VALUES ('x', 'X')");
    await old.customStatement("INSERT INTO sessions (id, name, started_at, status) VALUES (1, 'Push', 1790000000, 'finished')");
    await old.customStatement(
        "INSERT INTO session_exercises (id, session_id, exercise_id, position, rep_min, rep_max, target_sets, rest_seconds) VALUES (1, 1, 'x', 0, 6, 8, 2, 120)");
    await old.customStatement('INSERT INTO workout_sets (session_exercise_id, position, weight, reps, target_rir) VALUES (1, 0, 60, 8, 1)');
    await old.close();
    final backups = <int>[];
    final db = AppDatabase(schema.newConnection(), backup: (from, json) async => backups.add(from));
    await verifier.migrateAndValidate(db, 22);
    final set = (await db.select(db.workoutSets).get()).single;
    expect((set.weight, set.reps, set.targetRir, set.fullWeight, set.fullReps, set.fullRir), (60, 8, 1, null, null, null));
    expect(backups, [21], reason: 'a full export first');
    await db.close();
  });
}
