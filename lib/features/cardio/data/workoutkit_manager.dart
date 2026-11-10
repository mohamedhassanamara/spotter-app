import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../domain/custom_workout.dart';
import '../domain/intensity_options.dart';
import '../domain/plan_models.dart';
import '../domain/workoutkit_ledger.dart';
import '../domain/zones.dart';
import 'cardio_history_providers.dart';
import 'cardio_providers.dart';
import 'workoutkit_service.dart';

/// Sends sessions to the Watch's Workout app with WorkoutKit and keeps a record of what it sent ([WorkoutKitLedger]):
///  - one scheduled workout per session: a new option or machine replaces it, and sending the same thing twice does nothing;
///  - nothing is removed on its own: the person deletes the workout themselves. Only with Settings → Cardio → "Remove from Watch after linking"
///    on is it removed once its Health workout is linked (a workout the person already deleted is not an error).
/// Housekeeping never throws into the flow it runs in.
class WorkoutKitManager {
  WorkoutKitManager(this._ref);
  final Ref _ref;

  static const _key = 'workoutkit_ledger';

  WorkoutKitService get _service => _ref.read(workoutKitServiceProvider);

  Future<WorkoutKitLedger> _load() async => WorkoutKitLedger.decode(await _ref.read(databaseProvider).getSetting(_key));
  Future<void> _save(WorkoutKitLedger l) => _ref.read(databaseProvider).putSetting(_key, l.encode());

  /// What was sent for [sessionKey] (null: nothing).
  Future<ScheduledWorkout?> sentFor(String sessionKey) async => (await _load()).forSession(sessionKey);

  /// Schedules [session] with the chosen [option] for [date] (the session's day). The same session, machine, option and day again is a no-op
  /// (the earlier workout stays); anything different replaces the earlier one.
  Future<ScheduleResult> schedule(PlannedSession session, IntensityOption option, HrZones zones, DateTime date) async {
    final ledger = await _load();
    final day = WorkoutKitLedger.dayKey(date);
    final old = ledger.forSession(session.key);
    if (old != null && old.day == day && old.modality == session.modality.name && old.intensity == option.kind.name) {
      return ScheduleResult('ok', id: old.planId);
    }
    final workout = buildCustomWorkout(session, zones, rangeBias: option.rangeBias);
    final r = await _service.schedule(workout.toChannel(date));
    if (!r.ok) return r;
    final replaced = ledger.replace(ScheduledWorkout(planId: r.id!, sessionKey: session.key, day: day, modality: session.modality.name, intensity: option.kind.name));
    await _save(ledger);
    if (replaced.isNotEmpty) await _service.remove(replaced);
    return r;
  }

  Future<void> attachRecord(String sessionKey, int recordId) async {
    final ledger = await _load();
    final e = ledger.forSession(sessionKey);
    if (e == null) return;
    ledger.replace(e.withRecord(recordId, _ref.read(clockProvider)()));
    await _save(ledger);
  }

  /// Takes the session's scheduled workout off the Watch (a session cancelled in Spotter). A workout already deleted by hand is fine.
  Future<void> release(String sessionKey) async {
    try {
      final ledger = await _load();
      final ids = ledger.takeForSession(sessionKey);
      if (ids.isEmpty) return;
      await _service.remove(ids);
      await _save(ledger);
    } catch (_) {}
  }

  /// A Health workout was linked to the session: with "Remove from Watch after linking" on, its scheduled workout goes too.
  Future<void> afterLinked(String sessionKey) async {
    if (!_ref.read(currentCardioSettingsProvider).removeAfterLinking) return;
    await release(sessionKey);
  }

  /// At launch, with the setting on: scheduled workouts whose session is finished are removed (the Watch may have been out of reach when it was linked).
  Future<void> sweepLinked() async {
    try {
      await _ref.read(cardioSettingsProvider.future);
      if (!_ref.read(currentCardioSettingsProvider).removeAfterLinking) return;
      final ledger = await _load();
      final repo = _ref.read(cardioSessionRepositoryProvider);
      for (final e in [...ledger.entries]) {
        if (e.recordId == null) continue;
        final rec = await repo.byId(e.recordId!);
        if (rec == null || rec.finished) await release(e.sessionKey);
      }
    } catch (_) {}
  }
}

final workoutKitManagerProvider = Provider((ref) => WorkoutKitManager(ref));
