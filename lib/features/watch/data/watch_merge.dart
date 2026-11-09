import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../coach/domain/guardrail.dart';
import '../../workout/data/finish_service.dart';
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

  static const _guardrail = Guardrail();

  AppDatabase get _db => _ref.read(databaseProvider);

  static String externalIdOf(String uuid) => 'watch:$uuid';
  static String linkKey(String uuid) => 'watch_link:$uuid';

  Future<Session?> existing(String uuid) =>
      (_db.select(_db.sessions)..where((t) => t.externalId.equals(externalIdOf(uuid)))).getSingleOrNull();

  Future<MergeOutcome> mergeStrength(WatchStrengthResult r) async {
    final done = await existing(r.uuid);
    if (done != null) return MergeOutcome(sessionId: done.id, duplicate: true);
    if (r.completedSets == 0) return const MergeOutcome(sessionId: null, duplicate: false);

    final sessionId = await _db.transaction(() async {
      final id = await _db.into(_db.sessions).insert(SessionsCompanion.insert(
            name: r.routineName,
            routineId: Value(r.routineId),
            startedAt: r.startedAt,
            endedAt: Value(r.endedAt),
            source: const Value('watch'),
            externalId: Value(externalIdOf(r.uuid)),
          ));
      var pos = 0;
      for (final e in r.exercises) {
        final ex = await _db.into(_db.sessionExercises).insert(SessionExercisesCompanion.insert(
              sessionId: id,
              exerciseId: e.exerciseId,
              position: pos++,
              repMin: e.repMin,
              repMax: e.repMax,
              targetSets: e.sets.where((s) => !s.warmup && !s.drop).length,
              restSeconds: e.rest,
              targetRir: Value(e.rir),
              suggestedWeight: Value(e.suggestedWeight),
              suggestedReps: Value(e.suggestedReps),
              routineExerciseId: Value(e.routineExerciseId),
              supersetGroup: Value(e.superset),
            ));
        var sp = 0;
        for (final s in e.sets) {
          final working = !s.warmup && !s.drop;
          await _db.into(_db.workoutSets).insert(WorkoutSetsCompanion.insert(
                sessionExerciseId: ex,
                position: sp++,
                isWarmup: Value(s.warmup),
                weight: Value(s.weight),
                reps: Value(s.reps),
                rpe: Value(s.rpe),
                completed: const Value(true),
                completedAt: Value(s.at),
                suggestedWeight: Value(working ? e.suggestedWeight : null),
                suggestedReps: Value(working ? e.suggestedReps : null),
                isOverride: Value(working && _guardrail.isOverride(weight: s.weight, suggested: e.suggestedWeight, isWarmup: false)),
                setType: Value(s.drop ? 'drop' : null),
              ));
        }
      }
      return id;
    });
    await _db.putSetting(linkKey(r.uuid), jsonEncode({'session': sessionId, if (r.hkWorkoutUuid != null) 'hk': r.hkWorkoutUuid}));

    final catalog = await _ref.read(catalogProvider.future);
    final summary = await _ref.read(finishServiceProvider).finish(
          sessionId: sessionId,
          now: r.endedAt,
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
