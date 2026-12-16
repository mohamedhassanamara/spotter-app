import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  test('v1 → current creates the media tables and keeps existing data', () async {
    final schema = await verifier.schemaAt(1);
    final old = v1.DatabaseAtV1(schema.newConnection());
    await old.customStatement(
      "INSERT INTO sessions (name, started_at, status) VALUES ('Push A', 1760000000, 'finished')",
    );
    await old.customStatement("INSERT INTO app_settings (key, value) VALUES ('weekly_goal', '5')");
    await old.close();

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 16);
    expect((await db.select(db.sessions).get()).single.name, 'Push A');
    expect(await db.getSetting('weekly_goal'), '5');
    expect(await db.select(db.mediaMatches).get(), isEmpty);
    expect(await db.select(db.pinnedVideos).get(), isEmpty);
    await db.close();
  });
  test('v2 → v3 adds program/prescription columns, keeps data', () async {
    final schema = await verifier.schemaAt(2);
    final old = v2.DatabaseAtV2(schema.newConnection());
    await old.customStatement("INSERT INTO routines (name, position, created_at) VALUES ('Push A', 0, 1760000000)");
    await old.close();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 16);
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
    await verifier.migrateAndValidate(db, 16);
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
    await verifier.migrateAndValidate(db, 16);
    final e = (await db.select(db.sessionExercises).get()).single;
    expect(e.restEnabled, isTrue);
    expect(e.supersetGroup, isNull);
    expect((await db.select(db.workoutSets).get()).single.setType, isNull);
    await db.close();
  });

  test('v5 → v6 adds the ExerciseDB V2 mapping table', () async {
    final schema = await verifier.schemaAt(5);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 16);
    expect(await db.select(db.edbV2Maps).get(), isEmpty);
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
    await verifier.migrateAndValidate(db, 16);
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
    await verifier.migrateAndValidate(db, 16);
    await db.close();
  });

  test('v8 → v9 adds the partials flag (false for existing sets)', () async {
    final schema = await verifier.schemaAt(8);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 16);
    await db.close();
  });

  test('v9 → v10 adds daily food energy and protein', () async {
    final schema = await verifier.schemaAt(9);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 16);
    await db.close();
  });

  test('v10 → v11 adds the set plan-adjustment columns', () async {
    final schema = await verifier.schemaAt(10);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 16);
    await db.close();
  });

  test('v11 → v12 adds the actual rest taken per set (null for existing sets)', () async {
    final schema = await verifier.schemaAt(11);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 16);
    await db.close();
  });

  test('v12 → v14 keeps lifting data (a v12 install never had cardio sessions)', () async {
    final schema = await verifier.schemaAt(12);
    final old = v12.DatabaseAtV12(schema.newConnection());
    await old.customStatement("INSERT INTO sessions (name, started_at, status) VALUES ('Push A', 1760000000, 'finished')");
    await old.close();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 16);
    expect((await db.select(db.sessions).get()).single.name, 'Push A');
    expect(await db.select(db.importedSessions).get(), isEmpty, reason: 'a v12 install never had cardio data');
    await db.close();
  });

  test('v1 → v15 in one go', () async {
    final schema = await verifier.schemaAt(1);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 16);
    await db.close();
  });

  test('v14 → v15 adds the empty store tables (wallet, purchases, boosts, shields, rewards) and keeps data', () async {
    final schema = await verifier.schemaAt(14);
    final old = v14.DatabaseAtV14(schema.newConnection());
    await old.customStatement("INSERT INTO sessions (name, started_at, status) VALUES ('Push A', 1760000000, 'finished')");
    await old.close();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 16);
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
    await verifier.migrateAndValidate(db, 16);
    expect((await db.select(db.creditLedger).get()).single.amount, 20);
    expect(await db.select(db.rewardClaims).get(), isEmpty);
    expect(await db.select(db.inventoryItems).get(), isEmpty);
    await db.close();
  });
}
