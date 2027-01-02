import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/providers.dart';
import '../../export/domain/export_schema.dart';
import '../../workout/domain/set_targets.dart';

final spotterImportProvider = Provider((ref) => SpotterImportService(ref.watch(databaseProvider)));

/// Why a file cannot be imported, in words for the person holding it.
class SpotterImportException implements Exception {
  const SpotterImportException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// What a file holds, shown before anything is written.
class SpotterImportPreview {
  const SpotterImportPreview({required this.workouts, required this.sets, required this.routines, required this.bodyweights, required this.from, required this.to, required this.known});
  final int workouts;
  final int sets;
  final int routines;
  final int bodyweights;
  final DateTime? from;
  final DateTime? to;

  /// Workouts of the file that are here already (they are skipped).
  final int known;

  int get fresh => workouts - known;
}

class SpotterImportResult {
  const SpotterImportResult({required this.workouts, required this.sets, required this.routines, required this.everything});
  final int workouts;
  final int sets;
  final int routines;

  /// True when XP, credits and the wardrobe came along (the app was empty before).
  final bool everything;
}

/// Reads the file another Spotter wrote (Settings → Export, docs/export_schema.md) into this one.
///
/// - Into an app without finished workouts everything comes: training, body weight, XP, achievements, credits and what was bought, with
///   the same row ids, so what refers to a workout still does.
/// - Into an app that has been used, only training comes, added to what is there; workouts that are here already are skipped.
///
/// One transaction: it all arrives or nothing changes. A full backup is written first.
class SpotterImportService {
  SpotterImportService(this._db);
  final AppDatabase _db;

  static Map<String, dynamic> parse(String text) {
    final Object? j;
    try {
      j = jsonDecode(text);
    } on FormatException {
      throw const SpotterImportException("This file can't be read. Choose the .json file from Settings → Export.");
    }
    if (j is! Map<String, dynamic> || j['app'] != 'spotter' || j['sessions'] is! List) {
      throw const SpotterImportException("This isn't a Spotter export. Choose the .json file from Settings → Export.");
    }
    if ((j['schema_version'] as num? ?? 0) > exportSchemaVersion) {
      throw const SpotterImportException('This file comes from a newer Spotter. Update this app first.');
    }
    return j;
  }

  static List<Map<String, dynamic>> _list(Object? v) => v is List ? v.cast<Map<String, dynamic>>() : const [];
  static DateTime _at(Object? v) => DateTime.parse(v as String).toLocal();
  static DateTime? _atOrNull(Object? v) => v == null ? null : _at(v);
  static double? _d(Object? v) => (v as num?)?.toDouble();
  static int? _i(Object? v) => (v as num?)?.toInt();

  /// Two workouts are the same when they started in the same second.
  static int _second(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;

  Future<Set<int>> _starts() async => {for (final s in await (_db.select(_db.sessions)..where((t) => t.status.equals('finished'))).get()) _second(s.startedAt)};

  Future<SpotterImportPreview> preview(Map<String, dynamic> doc) async {
    final sessions = _list(doc['sessions']);
    final here = await _starts();
    final starts = [for (final s in sessions) _at(s['started_at'])]..sort();
    return SpotterImportPreview(
      workouts: sessions.length,
      sets: sessions.fold(0, (n, s) => n + _list(s['exercises']).fold(0, (m, e) => m + _list(e['sets']).where((x) => x['is_warmup'] != true).length)),
      routines: _list(doc['routines']).length,
      bodyweights: _list(doc['bodyweights']).length,
      from: starts.firstOrNull,
      to: starts.lastOrNull,
      known: starts.where((t) => here.contains(_second(t))).length,
    );
  }

  Future<SpotterImportResult> import(Map<String, dynamic> doc, {required DateTime now}) async {
    if (await (_db.select(_db.sessions)..where((t) => t.status.equals('active'))..limit(1)).getSingleOrNull() != null) {
      throw const SpotterImportException('Finish or discard the workout that is running, then import.');
    }
    if (_db.saveExport != null) await _db.saveExport!('before-import', await _db.exportAllTables());
    return _db.transaction(() async {
      final here = await _starts();
      final everything = here.isEmpty;
      final known = {for (final e in await _db.select(_db.exercises).get()) e.id};

      Future<void> exercise(String id, String name, {Map<String, dynamic>? custom}) async {
        if (!known.add(id)) return;
        await _db.into(_db.exercises).insert(ExercisesCompanion.insert(
              id: id,
              name: name,
              primaryMuscles: Value(jsonEncode(custom?['primary_muscles'] ?? const <String>[])),
              secondaryMuscles: Value(jsonEncode(custom?['secondary_muscles'] ?? const <String>[])),
              equipment: Value(custom?['equipment'] as String?),
              mechanic: Value(custom?['mechanic'] as String?),
              notes: Value(custom?['notes'] as String?),
              isCustom: const Value(true),
            ));
      }

      for (final c in _list(doc['custom_exercises'])) {
        await exercise(c['id'] as String, c['name'] as String, custom: c);
      }

      // Routines. In an app that is still empty they replace the starter plan; otherwise they are added.
      if (everything && _list(doc['routines']).isNotEmpty) {
        await _db.delete(_db.routineExercises).go();
        await _db.delete(_db.routines).go();
      }
      final routineIds = <int, int>{};
      final names = {for (final r in await _db.select(_db.routines).get()) r.name};
      var position = await _db.routines.count().getSingle();
      var routines = 0;
      for (final r in _list(doc['routines'])) {
        final name = r['name'] as String;
        if (!everything && names.contains(name)) continue;
        final id = await _db.into(_db.routines).insert(RoutinesCompanion.insert(
              id: everything ? Value(_i(r['id'])!) : const Value.absent(),
              name: name,
              position: Value(position++),
              createdAt: _at(r['created_at']),
            ));
        routineIds[_i(r['id'])!] = id;
        routines++;
        final groups = <int, int>{};
        for (final e in _list(r['exercises'])) {
          await exercise(e['exercise_id'] as String, e['exercise_name'] as String? ?? e['exercise_id'] as String);
          final sets = [for (final x in _list(e['sets'])) PlannedSet(_i(x['rep_min'])!, _i(x['rep_max'])!, _i(x['target_rir']) ?? 2)];
          final row = await _db.into(_db.routineExercises).insert(RoutineExercisesCompanion.insert(
                routineId: id,
                exerciseId: e['exercise_id'] as String,
                position: _i(e['position'])!,
                repMin: _i(e['override_rep_min'] ?? e['rep_min'])!,
                repMax: _i(e['override_rep_max'] ?? e['rep_max'])!,
                targetSets: _i(e['target_sets'])!,
                restSeconds: _i(e['rest_s'])!,
                targetRir: Value(_i(e['target_rir']) ?? 2),
                displayName: Value(e['display_name'] as String?),
                warmupSets: Value(_i(e['warmup_sets'])),
                setTargets: Value(sets.isEmpty ? null : PlannedSet.encodeAll(sets)),
                alternatives: Value(encodeAlternatives([for (final id in (e['alternatives'] as List<dynamic>? ?? const [])) id as String])),
              ));
          final g = _i(e['superset_group']);
          if (g != null) {
            await (_db.update(_db.routineExercises)..where((t) => t.id.equals(row))).write(RoutineExercisesCompanion(supersetGroup: Value(groups[g] ??= row)));
          }
        }
      }

      // Workouts.
      final sessionIds = <int, int>{};
      var workouts = 0, sets = 0;
      for (final s in _list(doc['sessions'])) {
        final start = _at(s['started_at']);
        if (!here.add(_second(start))) continue;
        final id = await _db.into(_db.sessions).insert(SessionsCompanion.insert(
              id: everything ? Value(_i(s['id'])!) : const Value.absent(),
              routineId: Value(routineIds[_i(s['routine_id'])]),
              name: s['name'] as String,
              startedAt: start,
              endedAt: Value(_atOrNull(s['ended_at'])),
              notes: Value(s['notes'] as String? ?? ''),
              status: const Value('finished'),
              readinessScore: Value(_i(s['readiness_score'])),
              readinessBand: Value(s['readiness_band'] as String?),
              healthSynced: Value(s['health_synced'] == true),
              xpEarned: Value(everything ? _i(s['xp_earned']) ?? 0 : 0),
              source: Value(s['source'] as String? ?? 'app'),
              externalId: Value(s['external_id'] as String?),
            ));
        sessionIds[_i(s['id'])!] = id;
        workouts++;
        for (final e in _list(s['exercises'])) {
          await exercise(e['exercise_id'] as String, e['exercise_name'] as String? ?? e['exercise_id'] as String);
          final exId = await _db.into(_db.sessionExercises).insert(SessionExercisesCompanion.insert(
                sessionId: id,
                exerciseId: e['exercise_id'] as String,
                position: _i(e['position'])!,
                notes: Value(e['notes'] as String? ?? ''),
                repMin: _i(e['rep_min'])!,
                repMax: _i(e['rep_max'])!,
                targetSets: _i(e['target_sets'])!,
                restSeconds: _i(e['rest_s'])!,
                targetRir: Value(_i(e['target_rir']) ?? 2),
                suggestionKind: Value(e['suggestion_kind'] as String? ?? 'none'),
                suggestedWeight: Value(_d(e['suggested_weight'])),
                suggestedReps: Value(_i(e['suggested_reps'])),
                suggestedSets: Value(_i(e['suggested_sets'])),
                displayName: Value(e['display_name'] as String?),
              ));
          for (final w in _list(e['sets'])) {
            final type = w['set_type'] as String?;
            await _db.into(_db.workoutSets).insert(WorkoutSetsCompanion.insert(
                  sessionExerciseId: exId,
                  position: _i(w['position'])!,
                  isWarmup: Value(w['is_warmup'] == true),
                  weight: Value(_d(w['weight_kg']) ?? 0),
                  reps: Value(_i(w['reps']) ?? 0),
                  rpe: Value(_d(w['rpe'])),
                  completed: Value(w['completed'] != false),
                  completedAt: Value(_atOrNull(w['completed_at'])),
                  suggestedWeight: Value(_d(w['suggested_weight_kg'])),
                  suggestedReps: Value(_i(w['suggested_reps'])),
                  isOverride: Value(w['is_override'] == true),
                  overrideReason: Value(w['override_reason'] as String?),
                  // Older files have no per-set target, only whether the reps fell below it.
                  targetRepMin: Value(_i(w['target_rep_min']) ?? (w['is_ego_set'] == true ? (_i(w['reps']) ?? 0) + 1 : null)),
                  targetRepMax: Value(_i(w['target_rep_max'])),
                  targetRir: Value(_i(w['target_rir'])),
                  fullWeight: Value(_d(w['full_weight_kg'])),
                  fullReps: Value(_i(w['full_reps'])),
                  fullRir: Value(_i(w['full_rir'])),
                  setType: Value(type == 'warmup' || type == 'working' ? null : type),
                  partials: Value(w['partials'] == true),
                  restSeconds: Value(_i(w['rest_seconds'])),
                ));
            sets++;
          }
        }
      }

      // Body weight and Health days.
      // (Only what was here before counts as "already here": two weigh-ins of the file may share a second.)
      final weighed = {for (final b in await _db.select(_db.bodyWeights).get()) (_second(b.measuredAt), b.kg)};
      for (final b in _list(doc['bodyweights'])) {
        final at = _at(b['measured_at']), kg = _d(b['kg'])!;
        if (weighed.contains((_second(at), kg))) continue;
        await _db.into(_db.bodyWeights).insert(BodyWeightsCompanion.insert(measuredAt: at, kg: kg, source: b['source'] as String));
      }
      for (final d in _list(doc['readiness_days'])) {
        await _db.into(_db.dailyMetrics).insert(
              DailyMetricsCompanion.insert(
                date: d['date'] as String,
                hrvMs: Value(_d(d['hrv_ms'])),
                restingHr: Value(_d(d['resting_hr_bpm'])),
                sleepMinutes: Value(_d(d['sleep_minutes'])),
                activeEnergyKcal: Value(_d(d['active_energy_kcal'])),
                readinessScore: Value(_i(d['readiness_score'])),
                readinessBand: Value(d['readiness_band'] as String?),
                calibrating: Value(d['calibrating'] != false),
                explanation: Value(d['explanation'] as String? ?? ''),
                updatedAt: now,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
      for (final c in _list(doc['cardio_sessions'])) {
        await _db.into(_db.importedSessions).insert(
              ImportedSessionsCompanion.insert(
                healthWorkoutId: c['health_workout_id'] as String,
                activityType: c['activity_type'] as String,
                title: c['title'] as String,
                startedAt: _at(c['started_at']),
                endedAt: _at(c['ended_at']),
                durationSec: _i(c['duration_s'])!,
                avgHr: Value(_d(c['avg_hr_bpm'])),
                maxHr: Value(_d(c['max_hr_bpm'])),
                kcal: Value(_d(c['kcal'])),
                distanceM: Value(_d(c['distance_m'])),
                hrDriftPct: Value(_d(c['hr_drift_pct'])),
                hrRecovery1m: Value(_d(c['hr_recovery_1m_bpm'])),
                load: Value(_d(c['load'])),
                rating: Value(c['rating'] as String?),
                xpEarned: Value(everything ? _i(c['xp_earned']) ?? 0 : 0),
                origin: Value(c['origin'] as String? ?? 'health'),
                zoneSecondsJson: Value(c['zone_seconds'] == null ? null : jsonEncode(c['zone_seconds'])),
                planId: Value(c['plan_id'] as String?),
                planKey: Value(c['plan_key'] as String?),
                planWeek: Value(_i(c['plan_week'])),
                intensity: Value(c['intensity'] as String?),
                completionPct: Value(_d(c['completion_pct'])),
                inZonePct: Value(_d(c['in_zone_pct'])),
                aboveZonePct: Value(_d(c['above_zone_pct'])),
                heartPoints: Value(c['heart_points'] as String?),
                plannedJson: Value(c['planned'] == null ? null : jsonEncode(c['planned'])),
                importedAt: now,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
      for (final f in _list(doc['ego_freezes'])) {
        if (!everything) break;
        await _db.into(_db.egoFreezes).insert(EgoFreezesCompanion.insert(
              exerciseId: f['exercise_id'] as String,
              startedAt: _at(f['started_at']),
              until: _at(f['until']),
              baseWeight: _d(f['base_weight_kg'])!,
              reason: f['reason'] as String,
            ));
      }
      for (final a in _list(doc['achievements'])) {
        await _db.into(_db.achievementsUnlocked).insert(AchievementsUnlockedCompanion.insert(key: a['key'] as String, unlockedAt: _at(a['unlocked_at'])), mode: InsertMode.insertOrIgnore);
      }
      if (everything) await _everythingElse(doc);
      return SpotterImportResult(workouts: workouts, sets: sets, routines: routines, everything: everything);
    });
  }

  /// XP, credits, wardrobe and looks: only into an empty app, so nothing is counted twice. The wallet is taken over row by row with its
  /// ids: a purchase still points at what paid for it.
  Future<void> _everythingElse(Map<String, dynamic> doc) async {
    await _db.delete(_db.xpEvents).go();
    for (final x in _list(doc['xp_events'])) {
      await _db.into(_db.xpEvents).insert(XpEventsCompanion.insert(
            id: Value(_i(x['id'])!),
            at: _at(x['at']),
            amount: _i(x['amount'])!,
            reason: x['reason'] as String,
            sessionId: Value(_i(x['session_id'])),
            weekStart: Value(x['week_start'] as String?),
          ));
    }
    final store = doc['store'];
    if (store is! Map<String, dynamic>) return;
    for (final t in [_db.creditLedger, _db.ownedItems, _db.xpBoosts, _db.streakShields, _db.realRewards, _db.rewardRedemptions, _db.rewardClaims, _db.inventoryItems]) {
      await _db.delete(t as TableInfo<Table, dynamic>).go();
    }
    for (final r in _list(store['ledger'])) {
      await _db.into(_db.creditLedger).insert(CreditLedgerCompanion.insert(
            id: Value(_i(r['id'])!),
            at: _at(r['at']),
            amount: _i(r['amount'])!,
            kind: r['kind'] as String,
            reason: r['reason'] as String,
            sourceEventId: Value(r['source_event_id'] as String?),
            sessionId: Value(_i(r['session_id'])),
            reversesId: Value(_i(r['reverses_id'])),
            generation: Value(_i(r['generation']) ?? 0),
            note: Value(r['note'] as String? ?? ''),
            uncapped: Value(_i(r['uncapped'])),
          ));
    }
    for (final o in _list(store['owned_items'])) {
      await _db.into(_db.ownedItems).insert(OwnedItemsCompanion.insert(itemId: o['item_id'] as String, acquiredAt: _at(o['acquired_at']), ledgerId: Value(_i(o['ledger_id']))));
    }
    for (final b in _list(store['xp_boosts'])) {
      await _db.into(_db.xpBoosts).insert(XpBoostsCompanion.insert(
            id: Value(_i(b['id'])!),
            itemId: b['item_id'] as String,
            multiplier: _d(b['multiplier'])!,
            startedAt: _at(b['started_at']),
            expiresAt: Value(_atOrNull(b['expires_at'])),
            workoutsLeft: Value(_i(b['workouts_left'])),
            ledgerId: Value(_i(b['ledger_id'])),
          ));
    }
    for (final s in _list(store['streak_shields'])) {
      await _db.into(_db.streakShields).insert(StreakShieldsCompanion.insert(
            id: Value(_i(s['id'])!),
            boughtAt: _at(s['bought_at']),
            ledgerId: Value(_i(s['ledger_id'])),
            usedForDay: Value(s['used_for_day'] as String?),
            usedAt: Value(_atOrNull(s['used_at'])),
            noticeSeen: Value(s['used_at'] != null),
          ));
    }
    for (final r in _list(store['real_rewards'])) {
      await _db.into(_db.realRewards).insert(RealRewardsCompanion.insert(
            id: Value(_i(r['id'])!),
            name: r['name'] as String,
            emoji: r['emoji'] as String? ?? '',
            price: _i(r['price'])!,
            cooldownDays: Value(_i(r['cooldown_days'])),
            position: Value(_i(r['position']) ?? 0),
            createdAt: _at(r['created_at']),
          ));
    }
    for (final r in _list(store['reward_redemptions'])) {
      await _db.into(_db.rewardRedemptions).insert(RewardRedemptionsCompanion.insert(
            id: Value(_i(r['id'])!),
            rewardId: Value(_i(r['reward_id'])),
            name: r['name'] as String,
            emoji: r['emoji'] as String? ?? '',
            price: _i(r['price'])!,
            at: _at(r['at']),
            ledgerId: Value(_i(r['ledger_id'])),
          ));
    }
    for (final c in _list(store['reward_claims'])) {
      await _db.into(_db.rewardClaims).insert(RewardClaimsCompanion.insert(key: c['key'] as String, claimedAt: _at(c['claimed_at']), detail: Value(c['detail'] as String? ?? '')));
    }
    for (final i in _list(store['inventory'])) {
      await _db.into(_db.inventoryItems).insert(InventoryItemsCompanion.insert(
            id: Value(_i(i['id'])!),
            itemId: i['item_id'] as String,
            source: i['source'] as String,
            acquiredAt: _at(i['acquired_at']),
            usedAt: Value(_atOrNull(i['used_at'])),
          ));
    }
    final profile = store['profile'] is Map<String, dynamic> ? store['profile'] as Map<String, dynamic> : const <String, dynamic>{};
    final settings = <String, Object?>{
      'store_equipped_theme': store['equipped_theme'],
      'store_equipped_cosmetics': store['equipped_cosmetics'] == null ? null : jsonEncode(store['equipped_cosmetics']),
      'credits_weekly_target': store['weekly_target'],
      'profile_title': profile['title'],
      'profile_cover': profile['cover'],
      'profile_border': profile['border'],
      'profile_name': profile['name'],
      'profile_badges': profile['badges'],
      'daily_tasks_done': store['daily_tasks_done'] == null ? null : jsonEncode(store['daily_tasks_done']),
      if (doc['settings'] case final Map<String, dynamic> moved)
        for (final e in moved.entries)
          if (movableSettings.contains(e.key)) e.key: e.value,
    };
    for (final e in settings.entries) {
      if (e.value != null) await _db.putSetting(e.key, '${e.value}');
    }
  }
}
