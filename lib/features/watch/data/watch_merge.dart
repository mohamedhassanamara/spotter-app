import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../health_import/data/health_import_service.dart';
import '../../workout/data/finish_service.dart';
import '../../workout/data/session_writer.dart';
import '../domain/watch_schema.dart';

/// The result of merging a Watch workout.
class MergeOutcome {
  const MergeOutcome({required this.sessionId, this.summary, required this.duplicate});

  /// Null when the workout had no completed sets (nothing to record on the phone).
  final int? sessionId;

  /// Null for a duplicate (already merged: nothing runs twice).
  final SessionSummary? summary;
  final bool duplicate;
}

/// Turns what the Watch logged into a normal workout record on the phone, then runs the usual pipeline (XP, PRs, ranks, streak, achievements).
///  - Idempotent: the Watch's workout UUID is the record's external id, so a payload delivered twice changes nothing.
///  - The Watch already saved the Traditional Strength Training workout to Health: the phone passes no Health source to the pipeline, so it
///    never writes a second one.
///  - The HKWorkout UUID is kept with the record.
class WatchMerge {
  WatchMerge(this._ref);
  final Ref _ref;

  AppDatabase get _db => _ref.read(databaseProvider);

  static String externalIdOf(String uuid) => 'watch:$uuid';
  static String linkKey(String uuid) => 'watch_link:$uuid';

  Future<Session?> existing(String uuid) =>
      (_db.select(_db.sessions)..where((t) => t.externalId.equals(externalIdOf(uuid)))).getSingleOrNull();

  Future<MergeOutcome> mergeStrength(WatchStrengthResult r) async {
    final done = await existing(r.uuid);
    if (done != null) return MergeOutcome(sessionId: done.id, duplicate: true);
    if (r.completedSets == 0) return const MergeOutcome(sessionId: null, duplicate: false);

    final sessionId = await writeSession(
      _db,
      name: r.routineName,
      routineId: r.routineId,
      startedAt: r.startedAt,
      endedAt: r.endedAt,
      source: 'watch',
      externalId: externalIdOf(r.uuid),
      exercises: [
        for (final e in r.exercises)
          WrittenExercise(
            exerciseId: e.exerciseId,
            routineExerciseId: e.routineExerciseId,
            superset: e.superset,
            suggestedWeight: e.suggestedWeight,
            suggestedReps: e.suggestedReps,
            repMin: e.repMin,
            repMax: e.repMax,
            rest: e.rest,
            rir: e.rir,
            sets: [for (final s in e.sets) WrittenSet(warmup: s.warmup, weight: s.weight, reps: s.reps, rpe: s.rpe, drop: s.drop, at: s.at)],
          ),
      ],
    );
    if (r.hkWorkoutUuid != null) await _ref.read(healthImportProvider).recordLink(r.hkWorkoutUuid!, 'strength', sessionId);
    await _db.putSetting(linkKey(r.uuid), jsonEncode({'session': sessionId, if (r.hkWorkoutUuid != null) 'hk': r.hkWorkoutUuid}));

    final catalog = await _ref.read(catalogProvider.future);
    final summary = await _ref.read(finishServiceProvider).finish(
          sessionId: sessionId,
          now: _ref.read(clockProvider)(),
          endedAt: r.endedAt,
          catalog: catalog,
          settings: _ref.read(currentSettingsProvider),
          health: null, // the Watch saved the workout to Health already
        );
    return MergeOutcome(sessionId: sessionId, summary: summary, duplicate: false);
  }

  /// The Watch discarded the workout: the phone drops its record if it has one (it is only made after finishing, so normally none).
  Future<void> discard(String uuid) async {
    final s = await existing(uuid);
    if (s != null) await _ref.read(sessionRepositoryProvider).discard(s.id);
    await _db.deleteSetting(linkKey(uuid));
  }
}

final watchMergeProvider = Provider((ref) => WatchMerge(ref));
