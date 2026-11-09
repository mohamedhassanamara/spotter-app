import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../domain/intensity_options.dart';
import '../domain/live_hr.dart';
import '../domain/plan_models.dart';
import '../domain/schedule.dart';
import '../domain/session_results.dart';
import '../domain/watch_workout.dart';
import '../domain/workout_match.dart';
import '../domain/zones.dart';
import 'cardio_health_source.dart';
import 'cardio_history_providers.dart';
import 'cardio_providers.dart';
import 'cardio_session_repository.dart';
import 'cardio_zones.dart';
import 'workoutkit_manager.dart';
import 'workoutkit_service.dart';

/// The session chosen on the Cardio tab, waiting on the prep screen.
class CardioDraft extends Notifier<ScheduledSession?> {
  @override
  ScheduledSession? build() => null;
  void set(ScheduledSession? s) => state = s;
}

final cardioDraftProvider = NotifierProvider<CardioDraft, ScheduledSession?>(CardioDraft.new);

/// What came of sending a session to the Watch.
class SendOutcome {
  const SendOutcome(this.result, {this.recordId});
  final ScheduleResult result;
  final int? recordId;
}

/// The Watch is the source of truth: Spotter builds the workout, schedules it with WorkoutKit and, afterwards, reads what the Watch recorded
/// from Apple Health. It never starts, controls or syncs a running workout.
class WatchSessionActions {
  WatchSessionActions(this._ref);
  final Ref _ref;

  DateTime _now() => _ref.read(clockProvider)();

  /// Schedules [session] with [option] to the Watch (replacing an earlier one for the same session) and stores the session. A new stored
  /// session replaces an unfinished one for the same plan session, so choosing another option never leaves two behind.
  Future<SendOutcome> send(PlannedSession session, IntensityOption option, HrZones zones) async {
    final now = _now();
    final repo = _ref.read(cardioSessionRepositoryProvider);
    final r = await _ref.read(workoutKitManagerProvider).schedule(session, option, zones, now);
    if (!r.ok) return SendOutcome(r);
    for (final a in await repo.activeForKey(session.key)) {
      await repo.discard(a.row.id);
    }
    final id = await repo.start(planned: session, at: now, source: 'watch', intensity: option.kind, rangeBias: option.rangeBias);
    await _ref.read(workoutKitManagerProvider).attachRecord(session.key, id, now);
    return SendOutcome(r, recordId: id);
  }

  /// The workout as the Watch has it (for the list on the instructions screen).
  WatchWorkout workoutFor(CardioRecord rec, HrZones zones) => buildWatchWorkout(rec.planned, zones, rangeBias: rec.rangeBias);

  /// Looks for the Watch's workout in Health. Null while it has not synced yet.
  Future<CardioWorkout?> findWorkout(CardioRecord rec) async {
    final src = _ref.read(cardioHealthSourceProvider);
    final sentAt = rec.row.startedAt;
    final now = _now();
    try {
      final all = await src.workouts(sentAt.subtract(const Duration(hours: 1)), now.add(const Duration(minutes: 15)), withHr: true);
      return matchWatchWorkout(candidates: all, sentAt: sentAt, now: now, modality: rec.modality, plannedSeconds: rec.planned.seconds);
    } catch (_) {
      return null;
    }
  }

  /// Stores the results from the Watch's [workout] (its own recording: time, heart rate, distance), removes the scheduled workout and
  /// returns the stored session's id.
  Future<int> finishWith(CardioRecord rec, CardioWorkout workout, HrZones zones) async {
    final src = _ref.read(cardioHealthSourceProvider);
    final extra = await src.heartRateSamples(workout.start, workout.end.add(const Duration(seconds: 75)));
    final samples = combineHeartRate([workout.hr, extra]);
    final during = [for (final x in samples) if (!x.at.isAfter(workout.end)) x];
    final result = computeResult(
      session: rec.planned,
      zones: zones,
      samples: during,
      start: workout.start,
      elapsedSeconds: workout.end.difference(workout.start).inSeconds.toDouble(),
      hrRecovery1m: hrRecoveryFromSamples(samples, workout.end),
    );
    await _ref.read(cardioSessionRepositoryProvider).finish(
          rec.row.id,
          end: workout.end,
          startedAt: workout.start,
          result: result,
          actualModality: rec.planned.modality,
          source: 'watch',
          healthWorkoutId: workout.id,
          distanceM: workout.distanceM,
        );
    await _release(rec);
    return rec.row.id;
  }

  /// "Finish without the Watch's data": the session counts as done as planned, with no heart-rate results.
  Future<int> finishWithoutData(CardioRecord rec, HrZones zones) async {
    final result = computeResult(session: rec.planned, zones: zones, samples: const [], start: rec.row.startedAt, elapsedSeconds: rec.planned.seconds.toDouble());
    await _ref.read(cardioSessionRepositoryProvider).finish(rec.row.id, end: _now(), result: result, actualModality: rec.planned.modality, source: 'watch');
    await _release(rec);
    return rec.row.id;
  }

  /// Ends the session without saving it; its scheduled workout is removed from the Watch.
  Future<void> discard(CardioRecord rec) async {
    await _ref.read(cardioSessionRepositoryProvider).discard(rec.row.id);
    await _release(rec);
  }

  Future<void> _release(CardioRecord rec) => _ref.read(workoutKitManagerProvider).release(rec.planned.key);

  /// Zones for the machine of [rec].
  Future<HrZones> zonesOf(CardioRecord rec) async {
    final snap = await _ref.read(cardioSnapshotProvider.future);
    return zonesFor(snap, _ref.read(currentCardioSettingsProvider), rec.modality);
  }

  /// At every launch: sessions sent to the Watch on an earlier day and never finished are dropped (the day ended unused), then the Watch's
  /// scheduled workouts are swept (stale, duplicates, finished, unknown, and the ones whose Apple Workout is already in Health).
  Future<void> launchCleanup() async {
    final now = _now();
    final repo = _ref.read(cardioSessionRepositoryProvider);
    for (final a in await repo.activeBefore(DateTime(now.year, now.month, now.day))) {
      await repo.discard(a.row.id);
    }
    await _ref.read(workoutKitManagerProvider).sweep(now, doneKeys: await repo.finishedKeys());
  }
}

final watchSessionActionsProvider = Provider((ref) => WatchSessionActions(ref));
