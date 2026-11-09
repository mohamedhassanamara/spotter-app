import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/providers.dart';
import '../domain/intensity_options.dart';
import '../domain/modality.dart';
import '../domain/plan_models.dart';
import '../domain/watch_workout.dart';
import '../domain/workout_match.dart';
import '../domain/workoutkit_ledger.dart';
import '../domain/zones.dart';
import 'cardio_providers.dart';
import 'cardio_history_providers.dart';
import 'workoutkit_service.dart';

/// Keeps what Spotter schedules on the Watch tidy ([WorkoutKitLedger] has the rules): one workout per session (rescheduling or changing the
/// intensity replaces it), removal when the session ends, is discarded or its Apple Workout shows up in Health, and a sweep of everything
/// stale at every launch. Everything here is housekeeping: it never throws into the flow it runs in.
class WorkoutKitManager {
  WorkoutKitManager(this._ref);
  final Ref _ref;

  static const _key = 'workoutkit_ledger';

  WorkoutKitService get _service => _ref.read(workoutKitServiceProvider);

  Future<WorkoutKitLedger> _load() async => WorkoutKitLedger.decode(await _ref.read(databaseProvider).getSetting(_key));
  Future<void> _save(WorkoutKitLedger l) => _ref.read(databaseProvider).putSetting(_key, l.encode());

  /// Schedules [session] with the chosen [option] for today and replaces whatever was scheduled for the same session.
  Future<ScheduleResult> schedule(PlannedSession session, IntensityOption option, HrZones zones, DateTime now) async {
    final workout = buildWatchWorkout(session, zones, rangeBias: option.rangeBias);
    final r = await _service.schedule(workout.toChannel(now));
    if (!r.ok) return r;
    final ledger = await _load();
    final replaced = ledger.replace(ScheduledWorkout(planId: r.id!, sessionKey: session.key, day: WorkoutKitLedger.dayKey(now), modality: session.modality.name, intensity: option.kind.name));
    await _save(ledger);
    if (replaced.isNotEmpty) await _service.remove(replaced);
    return r;
  }

  /// The person went on with the stored session [recordId]: remembered with the scheduled workout, for the matching Apple Workout.
  Future<void> attachRecord(String sessionKey, int recordId, DateTime startedAt) async {
    final ledger = await _load();
    final e = ledger.forSession(sessionKey);
    if (e == null) return;
    ledger.replace(e.withRecord(recordId, startedAt));
    await _save(ledger);
  }

  /// The session is finished, discarded or ended: its scheduled workout is removed from the Watch.
  Future<void> release(String sessionKey) async {
    try {
      final ledger = await _load();
      final ids = ledger.takeForSession(sessionKey);
      if (ids.isEmpty) return;
      await _service.remove(ids);
      await _save(ledger);
    } catch (_) {}
  }

  /// Removes the scheduled workout once its Apple Workout is in Health (time overlap and activity type). True when it did.
  Future<bool> releaseIfWorkoutAppeared(String sessionKey) async {
    try {
      final e = (await _load()).forSession(sessionKey);
      if (e == null || e.startedAtMs == null) return false;
      final start = DateTime.fromMillisecondsSinceEpoch(e.startedAtMs!);
      final now = _ref.read(clockProvider)();
      final candidates = await _ref.read(cardioHealthSourceProvider).workouts(start.subtract(const Duration(hours: 2)), now.add(const Duration(minutes: 15)));
      final plannedSeconds = (await _ref.read(cardioSessionRepositoryProvider).byId(e.recordId ?? -1))?.row.plannedSeconds ?? 600;
      final m = matchWatchWorkout(candidates: candidates, sentAt: start, now: now, modality: CardioModality.fromName(e.modality) ?? CardioModality.treadmill, plannedSeconds: plannedSeconds);
      if (m == null) return false;
      await release(sessionKey);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// At every launch: removes what is stale (another day, a session already done, duplicates, workouts the ledger does not know), drops
  /// entries the person deleted by hand, and releases sessions whose Apple Workout is in Health. Returns how many were removed from the Watch.
  Future<int> sweep(DateTime now, {Set<String> doneKeys = const {}}) async {
    try {
      final ledger = await _load();
      final onWatch = await _service.scheduledIds();
      if (onWatch == null) {
        // WorkoutKit cannot be asked (no iOS 17, simulator): only the ledger's own stale entries can be dropped.
        ledger.takeStale(WorkoutKitLedger.dayKey(now), doneKeys: doneKeys);
        await _save(ledger);
        return 0;
      }
      ledger.forget([for (final e in ledger.entries) if (!onWatch.contains(e.planId)) e.planId]);
      final stale = ledger.takeStale(WorkoutKitLedger.dayKey(now), doneKeys: doneKeys);
      final orphans = ledger.unknown(onWatch);
      await _save(ledger);
      final n = await _service.remove([...stale, ...orphans]);
      for (final e in [...ledger.entries]) {
        if (e.recordId != null) await releaseIfWorkoutAppeared(e.sessionKey);
      }
      return n;
    } catch (_) {
      return 0;
    }
  }
}

final workoutKitManagerProvider = Provider((ref) => WorkoutKitManager(ref));
