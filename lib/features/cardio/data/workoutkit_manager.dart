import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../domain/plan_models.dart';
import '../domain/workoutkit_ledger.dart';
import '../domain/zones.dart';
import 'live_session_controller.dart';
import 'workoutkit_service.dart';

/// WorkoutKit is the fallback when the Spotter Watch app is not installed: it schedules the session into the Watch's Workout app, where the
/// person starts it. This keeps that tidy ([WorkoutKitLedger] has the rules): no duplicates, removal when the session is finished or cancelled,
/// and a cleanup of stale ones at launch.
class WorkoutKitManager {
  WorkoutKitManager(this._ref);
  final Ref _ref;

  static const _key = 'workoutkit_ledger';

  WorkoutKitService get _service => _ref.read(workoutKitServiceProvider);

  Future<WorkoutKitLedger> _load() async => WorkoutKitLedger.decode(await _ref.read(databaseProvider).getSetting(_key));
  Future<void> _save(WorkoutKitLedger l) => _ref.read(databaseProvider).putSetting(_key, l.encode());

  /// Schedules [s] for [when]'s day unless it already is. True when it is scheduled (now or before).
  Future<bool> scheduleOnce(PlannedSession s, HrZones zones, DateTime when) async {
    final ledger = await _load();
    final day = WorkoutKitLedger.dayKey(when);
    if (!ledger.shouldSchedule(s.key, day)) return true;
    final id = await _service.schedule(s, zones, when);
    if (id == null) return false;
    ledger.add(ScheduledWorkout(planId: id, sessionKey: s.key, day: day));
    await _save(ledger);
    return true;
  }

  /// The session [sessionKey] is finished or cancelled: its scheduled workout is removed from the Watch.
  Future<void> release(String sessionKey) async {
    try {
      final ledger = await _load();
      final ids = ledger.takeForSession(sessionKey);
      if (ids.isEmpty) return;
      await _service.remove(ids);
      await _save(ledger);
    } catch (_) {
      // Housekeeping must never get in the way of finishing a session.
    }
  }

  /// At launch: removes what is stale (another day, or a session that is already done). Returns how many were removed.
  Future<int> cleanupStale(DateTime now, {Set<String> doneKeys = const {}}) async {
    try {
      final ledger = await _load();
      final ids = ledger.takeStale(WorkoutKitLedger.dayKey(now), doneKeys: doneKeys);
      if (ids.isEmpty) return 0;
      final n = await _service.remove(ids);
      await _save(ledger);
      return n;
    } catch (_) {
      return 0;
    }
  }
}

final workoutKitManagerProvider = Provider((ref) => WorkoutKitManager(ref));
