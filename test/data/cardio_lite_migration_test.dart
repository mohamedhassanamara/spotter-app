import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';

import '../generated_migrations/schema.dart';
import '../generated_migrations/schema_v13.dart' as v13;

/// v13 → v14: the cardio plan feature is removed. Completed cardio sessions and their Health links become imported sessions; the plan, weeks and
/// session plans go; lifting data is not touched; a JSON backup of everything is made first.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;
  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  test('lifting history, a plan and completed sessions: backup first, sessions converted, plan dropped, lifting untouched', () async {
    final schema = await verifier.schemaAt(13);
    final old = v13.DatabaseAtV13(schema.newConnection());
    // Lifting history.
    await old.customStatement("INSERT INTO exercises (id, name) VALUES ('X', 'Bench')");
    await old.customStatement("INSERT INTO sessions (id, name, started_at, ended_at, status, xp_earned) VALUES (1, 'Push A', 1760000000, 1760003600, 'finished', 150)");
    await old.customStatement("INSERT INTO sessions (id, name, started_at, ended_at, status, xp_earned, source) VALUES (2, 'Pull', 1760100000, 1760103600, 'finished', 120, 'liftoff')");
    await old.customStatement("INSERT INTO session_exercises (id, session_id, exercise_id, position, rep_min, rep_max, target_sets, rest_seconds) VALUES (1, 1, 'X', 0, 6, 8, 2, 120)");
    await old.customStatement('INSERT INTO workout_sets (session_exercise_id, position, weight, reps) VALUES (1, 0, 60, 8)');
    await old.customStatement('INSERT INTO workout_sets (session_exercise_id, position, weight, reps) VALUES (1, 1, 60, 7)');
    await old.customStatement("INSERT INTO xp_events (at, amount, reason) VALUES (1760003600, 150, 'session')");
    // The cardio plan: settings.
    for (final e in {
      'cardio_questionnaire': '{"age":30}',
      'cardio_level': '4',
      'cardio_plan_start': '2026-10-05T00:00:00.000',
      'cardio_replans': '[]',
      'cardio_guide_seen': 'true',
      'cardio_leg_threshold': '12',
      'cardio_skipped_keys': '["w1-d0"]',
      'cardio_bike_offset': '7',
      'workoutkit_ledger': '{}',
      'health_links': '{"hk-1":{"k":"cardio","id":1}}',
      // What stays.
      'cardio_max_hr_manual': '188',
      'engine_peak_position': '6.5',
      'health_hidden': '["x"]',
      'weekly_goal': '4',
    }.entries) {
      await old.customStatement('INSERT INTO app_settings (key, value) VALUES (?, ?)', [e.key, e.value]);
    }
    // Cardio sessions: two finished with a Health link, one finished without, one still active.
    Future<void> cardio(int id, String status, String modality, String? hk, {int start = 1760200000, int? end, double? avg, String? zones}) => old.customStatement(
        "INSERT INTO cardio_sessions (id, plan_key, week, started_at, ended_at, status, type, modality, actual_modality, health_workout_id, avg_hr, max_hr, load, hr_drift_pct, hr_recovery1m, zone_seconds_json, rating, xp_earned, distance_m) VALUES (?, 'w1-d$id', 1, ?, ?, ?, 'easy', ?, NULL, ?, ?, 160, 55, 3.1, 22, ?, 'justRight', 120, 4200)",
        [id, start, end, status, modality, hk, avg, zones]);
    await cardio(1, 'finished', 'outdoorRun', 'hk-1', start: 1760200000, end: 1760201800, avg: 141, zones: '{"1":300,"2":1500}');
    await cardio(2, 'finished', 'bike', 'hk-2', start: 1760300000, end: 1760303600, avg: 130);
    await cardio(3, 'finished', 'elliptical', null, start: 1760400000, end: 1760401200);
    await cardio(4, 'active', 'treadmill', null, start: 1760500000);
    await old.close();

    String? backupJson;
    int? backupFrom;
    final db = AppDatabase(schema.newConnection(), backup: (from, json) async {
      backupFrom = from;
      backupJson = json;
    });
    await verifier.migrateAndValidate(db, 14);

    // The backup was made from the old data, before anything changed.
    expect(backupFrom, 13);
    final backup = jsonDecode(backupJson!) as Map<String, dynamic>;
    final tables = backup['tables'] as Map<String, dynamic>;
    expect((tables['cardio_sessions'] as List).length, 4);
    expect((tables['sessions'] as List).length, 2);
    expect((tables['workout_sets'] as List).length, 2);
    expect((tables['app_settings'] as List).any((r) => (r as Map)['key'] == 'cardio_questionnaire'), isTrue);

    // Lifting is untouched.
    final sessions = await db.select(db.sessions).get();
    expect(sessions.map((s) => (s.name, s.xpEarned, s.source)), [('Push A', 150, 'app'), ('Pull', 120, 'liftoff')]);
    expect((await db.select(db.workoutSets).get()).map((s) => (s.weight, s.reps)), [(60.0, 8), (60.0, 7)]);
    expect((await db.select(db.xpEvents).get()).single.amount, 150);

    // Finished cardio sessions are imported sessions, their Health links kept; the unfinished one is gone.
    final imported = await db.select(db.importedSessions).get();
    imported.sort((a, b) => a.startedAt.compareTo(b.startedAt));
    expect(imported.map((r) => r.healthWorkoutId), ['hk-1', 'hk-2', 'legacy-3']);
    expect(imported.map((r) => r.activityType), ['running', 'cycling', 'elliptical']);
    expect(imported.map((r) => r.origin), ['health', 'health', 'legacy']);
    expect(imported.first.durationSec, 1800);
    expect(imported.first.avgHr, 141);
    expect(imported.first.hrDriftPct, 3.1);
    expect(imported.first.hrRecovery1m, 22);
    expect(imported.first.load, 55);
    expect(imported.first.distanceM, 4200);
    expect(imported.first.rating, 'justRight');
    expect(imported.first.xpEarned, 120);
    expect(imported.first.zoneSecondsJson, '{"1":300,"2":1500}');

    // The plan, its weeks and session plans are gone; the table too.
    final tableNames = (await db.customSelect("SELECT name FROM sqlite_master WHERE type = 'table'").get()).map((r) => r.read<String>('name')).toSet();
    expect(tableNames, isNot(contains('cardio_sessions')));
    expect(tableNames, contains('imported_sessions'));
    for (final k in ['cardio_questionnaire', 'cardio_level', 'cardio_plan_start', 'cardio_replans', 'cardio_guide_seen', 'cardio_leg_threshold', 'cardio_skipped_keys', 'cardio_bike_offset', 'workoutkit_ledger', 'health_links']) {
      expect(await db.getSetting(k), isNull, reason: k);
    }
    // Settings that still mean something stay.
    expect(await db.getSetting('cardio_max_hr_manual'), '188');
    expect(await db.getSetting('engine_peak_position'), '6.5');
    expect(await db.getSetting('health_hidden'), '["x"]');
    expect(await db.getSetting('weekly_goal'), '4');
    await db.close();
  });

  test('a failing backup does not stop the migration', () async {
    final schema = await verifier.schemaAt(13);
    final old = v13.DatabaseAtV13(schema.newConnection());
    await old.customStatement("INSERT INTO sessions (name, started_at, status) VALUES ('Push A', 1760000000, 'finished')");
    await old.close();
    final db = AppDatabase(schema.newConnection(), backup: (_, _) async => throw StateError('disk full'));
    await verifier.migrateAndValidate(db, 14);
    expect((await db.select(db.sessions).get()).single.name, 'Push A');
    await db.close();
  });

  test('a fresh install has the imported_sessions table and one import per workout UUID', () async {
    final schema = await verifier.schemaAt(14);
    final db = AppDatabase(schema.newConnection());
    Future<void> insert() => db.customStatement(
        "INSERT INTO imported_sessions (health_workout_id, activity_type, title, started_at, ended_at, duration_sec, imported_at) VALUES ('u', 'running', 'Running', 1, 2, 1, 3)");
    await insert();
    await expectLater(insert(), throwsA(anything));
    await db.close();
  });
}
