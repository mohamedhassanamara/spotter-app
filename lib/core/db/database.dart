import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

import 'tables.dart';

export 'tables.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [
    Exercises,
    Routines,
    RoutineExercises,
    Sessions,
    SessionExercises,
    WorkoutSets,
    DailyMetrics,
    BodyWeights,
    EgoFreezes,
    XpEvents,
    AchievementsUnlocked,
    Quests,
    AppSettings,
    PinnedVideos,
    ImportedSessions,
    CreditLedger,
    OwnedItems,
    XpBoosts,
    StreakShields,
    RealRewards,
    RewardRedemptions,
    RewardClaims,
    InventoryItems,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e, {this.backup, this.saveExport});

  /// Called with a JSON export of every table before a migration changes anything (see [exportAllTables]).
  final Future<void> Function(int fromVersion, String json)? backup;

  /// Writes a full export ([exportAllTables]) next to the schema backups, before a data migration (e.g. library v2) changes anything.
  final Future<void> Function(String label, String json)? saveExport;

  /// The on-device database (Documents/spotter.sqlite). Before every upgrade it writes `Documents/backups/spotter-before-v<new>-from-v<old>-<time>.json`.
  factory AppDatabase.open() => AppDatabase(driftDatabase(name: 'spotter'), backup: _writeBackupFile, saveExport: writeExportFile);

  static Future<void> _writeBackupFile(int fromVersion, String json) => writeExportFile('v$latestSchema-from-v$fromVersion', json);

  /// `Documents/backups/spotter-before-<label>-<time>.json`.
  static Future<void> writeExportFile(String label, String json) async {
    final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/backups');
    await dir.create(recursive: true);
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    await File('${dir.path}/spotter-before-$label-$stamp.json').writeAsString(json, flush: true);
  }

  static const latestSchema = 22;

  @override
  int get schemaVersion => latestSchema;

  /// Every table as JSON `{table: [row, …]}`, read with plain SQL so it works on any schema version (blobs as base64).
  Future<String> exportAllTables() async {
    final names = await customSelect("SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name").get();
    final out = <String, Object?>{};
    for (final n in names) {
      final t = n.read<String>('name');
      final rows = await customSelect('SELECT * FROM "$t"').get();
      out[t] = [
        for (final r in rows) {for (final e in r.data.entries) e.key: e.value is List<int> ? base64Encode(e.value! as List<int>) : e.value},
      ];
    }
    return jsonEncode({'exportedAt': DateTime.now().toIso8601String(), 'tables': out});
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await customStatement('CREATE INDEX idx_sessions_started ON sessions (started_at)');
          await customStatement('CREATE INDEX idx_session_ex_session ON session_exercises (session_id)');
          await customStatement('CREATE INDEX idx_session_ex_exercise ON session_exercises (exercise_id)');
          await customStatement('CREATE INDEX idx_sets_session_ex ON workout_sets (session_exercise_id)');
          await customStatement('CREATE INDEX idx_routine_ex_routine ON routine_exercises (routine_id)');
          await customStatement(_externalIdIndex);
          await customStatement('CREATE INDEX idx_imported_started ON imported_sessions (started_at)');
          await _storeIndexes();
        },
        onUpgrade: (m, from, to) async {
          // Before anything changes: a full export of the app data (the cardio plan feature is removed in v14; v17 converts boosts, v18 adds warm-up sets to routines; v19 adds the plan columns to cardio sessions; v20 adds sets of their own and replacements to routines; v21 drops the links to other people's exercise pictures; v22 adds last time's set to the sets of a lighter day).
          if (from < 22 && backup != null) {
            try {
              await backup!(from, await exportAllTables());
            } catch (e) {
              // A backup that cannot be written must not leave the app unable to open; the migration only drops plan data.
              // ignore: avoid_print
              print('Pre-migration backup failed: $e');
            }
          }
          // Step by step, so any older install reaches the current version.
          if (from < 2) {
            await m.createTable(pinnedVideos);
          }
          if (from < 3) {
            await m.addColumn(routines, routines.programDay);
            await m.addColumn(routineExercises, routineExercises.programSlots);
            await m.addColumn(routineExercises, routineExercises.programRelation);
            await m.addColumn(routineExercises, routineExercises.programExercise);
            await m.addColumn(routineExercises, routineExercises.displayName);
            await m.addColumn(sessionExercises, sessionExercises.displayName);
            await m.addColumn(sessionExercises, sessionExercises.programSlots);
            await m.addColumn(sessionExercises, sessionExercises.programWeek);
            await m.addColumn(workoutSets, workoutSets.targetRepMin);
            await m.addColumn(workoutSets, workoutSets.targetRepMax);
            await m.addColumn(workoutSets, workoutSets.targetRir);
            await m.addColumn(workoutSets, workoutSets.technique);
          }
          if (from < 4) {
            await m.addColumn(sessions, sessions.source);
            await m.addColumn(sessions, sessions.externalId);
            await customStatement(_externalIdIndex);
          }
          if (from < 5) {
            await m.addColumn(workoutSets, workoutSets.setType);
            await m.addColumn(sessionExercises, sessionExercises.restEnabled);
            await m.addColumn(sessionExercises, sessionExercises.supersetGroup);
          }
          if (from < 7) {
            await m.addColumn(exercises, exercises.extraImages);
            await m.addColumn(exercises, exercises.source);
            await m.addColumn(exercises, exercises.credit);
          }
          if (from < 8) {
            await m.addColumn(routineExercises, routineExercises.overrideRepMin);
            await m.addColumn(routineExercises, routineExercises.overrideRepMax);
            await m.addColumn(routineExercises, routineExercises.supersetGroup);
            await m.addColumn(sessionExercises, sessionExercises.routineExerciseId);
            await m.addColumn(sessionExercises, sessionExercises.targetsEdited);
          }
          if (from < 9) {
            await m.addColumn(workoutSets, workoutSets.partials);
          }
          if (from < 10) {
            await m.addColumn(dailyMetrics, dailyMetrics.dietaryKcal);
            await m.addColumn(dailyMetrics, dailyMetrics.proteinG);
          }
          if (from < 11) {
            await m.addColumn(workoutSets, workoutSets.adjustedFrom);
            await m.addColumn(workoutSets, workoutSets.adjustReason);
          }
          if (from < 12) {
            await m.addColumn(workoutSets, workoutSets.restSeconds);
          }
          if (from < 14) {
            await m.createTable(importedSessions);
            await customStatement('CREATE INDEX IF NOT EXISTS idx_imported_started ON imported_sessions (started_at)');
            // v13 is the only version that has a `cardio_sessions` table (and the plan settings that went with it).
            if (from == 13) await _convertCardioPlanData();
          }
          if (from < 15) {
            // The store: credits ledger, owned items, XP boosts, streak shields, real-life rewards (all new, nothing converted).
            await m.createTable(creditLedger);
            await m.createTable(ownedItems);
            await m.createTable(xpBoosts);
            await m.createTable(streakShields);
            await m.createTable(realRewards);
            await m.createTable(rewardRedemptions);
            await _storeIndexes();
          }
          if (from < 16) {
            // Rewards claimed by hand and the inventory (both new, nothing converted).
            await m.createTable(rewardClaims);
            await m.createTable(inventoryItems);
          }
          if (from < 17) await convertTimedBoosts(DateTime.now());
          if (from < 18) await m.addColumn(routineExercises, routineExercises.warmupSets);
          if (from < 20) {
            await m.addColumn(routineExercises, routineExercises.setTargets);
            await m.addColumn(routineExercises, routineExercises.alternatives);
          }
          // Tables made above by `from < 14` have them already.
          if (from >= 14 && from < 19) {
            for (final c in [
              importedSessions.planId, importedSessions.planKey, importedSessions.planWeek, importedSessions.intensity, importedSessions.plannedJson,
              importedSessions.completionPct, importedSessions.inZonePct, importedSessions.aboveZonePct, importedSessions.heartPoints, importedSessions.healthSynced,
            ]) {
              await m.addColumn(importedSessions, c);
            }
          }
          if (from < 21) {
            // Every exercise has our own pictures: which animation of someone else's each one showed is no longer kept.
            await customStatement('DROP TABLE IF EXISTS media_matches');
            await customStatement('DROP TABLE IF EXISTS edb_v2_maps');
            if (from >= 7) await customStatement('ALTER TABLE exercises DROP COLUMN edb_v1_id');
          }
          if (from < 22) {
            // Lighter Yellow and Red days: what a set was last time.
            for (final c in [workoutSets.fullWeight, workoutSets.fullReps, workoutSets.fullRir]) {
              await m.addColumn(workoutSets, c);
            }
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  /// The retired 24-hour boosts → their workout-based replacements and how many workouts those last (`Consumable` in
  /// lib/features/store/domain/rewards.dart).
  static const _timedBoosts = {'boost:x2_24h': ('boost:x2_2w', 2), 'boost:x3_24h': ('boost:x3_2w', 2)};

  /// v17: XP boosts count workouts, never hours. Held 24-hour boosts (the inventory, used or not) become their replacement, so
  /// nothing anyone holds is lost. A 24-hour boost still running at [now] keeps running as its replacement, for its workouts less the
  /// workouts it already boosted, and at least 1 (it still had time left). One that had ended is closed (0 workouts left; its end
  /// time stays, for the history). Running it again changes nothing.
  Future<void> convertTimedBoosts(DateTime now) => transaction(() async {
        for (final e in _timedBoosts.entries) {
          await (update(inventoryItems)..where((t) => t.itemId.equals(e.key))).write(InventoryItemsCompanion(itemId: Value(e.value.$1)));
        }
        for (final b in await (select(xpBoosts)..where((t) => t.expiresAt.isNotNull())).get()) {
          final (newId, workouts) = _timedBoosts[b.itemId] ?? (b.itemId, 1);
          final running = !now.isBefore(b.startedAt) && now.isBefore(b.expiresAt!);
          var left = 0;
          if (running) {
            final boosted = await customSelect(
              "SELECT COUNT(DISTINCT session_id) AS n FROM xp_events WHERE reason = 'boost' AND at >= ?",
              variables: [Variable<DateTime>(b.startedAt)],
              readsFrom: {xpEvents},
            ).getSingle();
            left = (workouts - boosted.read<int>('n')).clamp(1, workouts);
          }
          await (update(xpBoosts)..where((t) => t.id.equals(b.id))).write(XpBoostsCompanion(
                itemId: Value(newId),
                workoutsLeft: Value(left),
                expiresAt: running ? const Value(null) : const Value.absent(),
              ));
        }
      });

  /// v14: the cardio plan feature is gone. Finished cardio sessions (with their Health links) become imported sessions; the plan, weeks,
  /// session plans and their settings are dropped. Lifting tables are not touched. v13 is the only version that has a `cardio_sessions` table.
  Future<void> _convertCardioPlanData() async {
    await customStatement("""
INSERT OR IGNORE INTO imported_sessions
  (health_workout_id, activity_type, title, started_at, ended_at, duration_sec, avg_hr, max_hr, kcal, distance_m,
   zone_seconds_json, hr_drift_pct, hr_recovery1m, load, rating, xp_earned, imported_at, origin)
SELECT
  COALESCE(health_workout_id, 'legacy-' || id),
  CASE COALESCE(actual_modality, modality)
    WHEN 'bike' THEN 'cycling' WHEN 'stairMachine' THEN 'stairs' WHEN 'elliptical' THEN 'elliptical' ELSE 'running' END,
  CASE COALESCE(actual_modality, modality)
    WHEN 'bike' THEN 'Cycling' WHEN 'stairMachine' THEN 'Stair climbing' WHEN 'elliptical' THEN 'Elliptical'
    WHEN 'treadmill' THEN 'Treadmill run' ELSE 'Running' END,
  started_at, COALESCE(ended_at, started_at),
  MAX(0, COALESCE(ended_at, started_at) - started_at),
  avg_hr, max_hr, NULL, distance_m, zone_seconds_json, hr_drift_pct, hr_recovery1m, load, rating, xp_earned,
  COALESCE(ended_at, started_at),
  CASE WHEN health_workout_id IS NULL THEN 'legacy' ELSE 'health' END
FROM cardio_sessions WHERE status = 'finished'
""");
    await customStatement('DROP TABLE IF EXISTS cardio_sessions');
    const dropped = [
      'cardio_questionnaire', 'cardio_level', 'cardio_plan_start', 'cardio_replans', 'cardio_monday_weeks_v1', 'cardio_guide_seen',
      'cardio_leg_threshold', 'cardio_leg_overrides', 'cardio_skipped_keys', 'cardio_remove_after_linking', 'cardio_bike_offset',
      'cardio_msg_last', 'workoutkit_ledger', 'health_links',
    ];
    for (final k in dropped) {
      await customStatement('DELETE FROM app_settings WHERE key = ?', [k]);
    }
  }

  /// One active earn per source event and generation, one reversal per row, and the lookups the wallet makes.
  Future<void> _storeIndexes() async {
    await customStatement(
        "CREATE UNIQUE INDEX IF NOT EXISTS idx_ledger_source ON credit_ledger (source_event_id, generation) WHERE kind IN ('earn', 'grant') AND source_event_id IS NOT NULL");
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS idx_ledger_reverses ON credit_ledger (reverses_id) WHERE reverses_id IS NOT NULL');
    await customStatement('CREATE INDEX IF NOT EXISTS idx_ledger_session ON credit_ledger (session_id)');
    await customStatement('CREATE INDEX IF NOT EXISTS idx_ledger_at ON credit_ledger (at)');
  }

  static const _externalIdIndex = 'CREATE UNIQUE INDEX IF NOT EXISTS idx_sessions_external ON sessions (source, external_id)';

  // ---- settings key/value ----

  Future<String?> getSetting(String key) async {
    final row = await (select(appSettings)..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> putSetting(String key, String value) =>
      into(appSettings).insertOnConflictUpdate(AppSettingsCompanion.insert(key: key, value: value));

  Future<void> deleteSetting(String key) => (delete(appSettings)..where((t) => t.key.equals(key))).go();

  Stream<Map<String, String>> watchSettings() =>
      select(appSettings).watch().map((rows) => {for (final r in rows) r.key: r.value});
}
