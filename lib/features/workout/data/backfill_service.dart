import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/domain/dates.dart';
import '../../health_import/data/health_import_service.dart';
import '../../watch/data/watch_snapshot_builder.dart';
import '../domain/backfill_draft.dart';
import 'finish_service.dart';
import 'session_writer.dart';

/// Workouts done without the app: saved as normal workouts (marked "logged afterwards") on their own date, so they count for history, PRs,
/// ranks, recovery, suggestions, the day streak and XP like any other.
class BackfillService {
  BackfillService(this._ref);
  final Ref _ref;

  AppDatabase get _db => _ref.read(databaseProvider);

  /// Finished workouts that started on [day].
  Future<List<Session>> workoutsOn(DateTime day) async {
    final from = dateOnly(day);
    final to = from.add(const Duration(days: 1));
    return (_db.select(_db.sessions)
          ..where((t) => t.status.equals('finished') & t.startedAt.isBiggerOrEqualValue(from) & t.startedAt.isSmallerThanValue(to))
          ..orderBy([(t) => OrderingTerm.asc(t.startedAt)]))
        .get();
  }

  /// A draft prefilled from a routine (the phone's own plan for it), or an empty one.
  Future<BackfillDraft> draftFor({required DateTime start, int durationMin = 60, int? routineId, String? routineName, String? healthWorkoutId}) async {
    final draft = BackfillDraft(start: start, durationMin: durationMin, name: routineName ?? 'Workout', routineId: routineId, healthWorkoutId: healthWorkoutId);
    if (routineId != null) {
      for (final j in await WatchSnapshotBuilder(_ref).planRoutine(routineId)) {
        draft.exercises.add(DraftExercise.fromPlan(j));
      }
    }
    return draft;
  }

  /// A draft from an existing session, to edit it.
  Future<BackfillDraft> draftFromSession(int sessionId) async {
    final s = await (_db.select(_db.sessions)..where((t) => t.id.equals(sessionId))).getSingle();
    final exs = await (_db.select(_db.sessionExercises)
          ..where((t) => t.sessionId.equals(sessionId))
          ..orderBy([(t) => OrderingTerm.asc(t.position)]))
        .get();
    final catalog = await _ref.read(catalogProvider.future);
    final draft = BackfillDraft(
      start: s.startedAt,
      durationMin: s.endedAt == null ? 60 : s.endedAt!.difference(s.startedAt).inMinutes.clamp(1, 600),
      name: s.name,
      routineId: s.routineId,
    );
    for (final e in exs) {
      final sets = await (_db.select(_db.workoutSets)
            ..where((t) => t.sessionExerciseId.equals(e.id))
            ..orderBy([(t) => OrderingTerm.asc(t.position)]))
          .get();
      draft.exercises.add(DraftExercise(
        exerciseId: e.exerciseId,
        name: e.displayName ?? catalog[e.exerciseId]?.name ?? e.exerciseId,
        routineExerciseId: e.routineExerciseId,
        superset: e.supersetGroup,
        repMin: e.repMin,
        repMax: e.repMax,
        rest: e.restSeconds,
        rir: e.targetRir,
        suggestedWeight: e.suggestedWeight,
        suggestedReps: e.suggestedReps,
        sets: [
          for (final x in sets)
            if (x.completed) DraftSet(warmup: x.isWarmup, weight: x.weight, reps: x.reps, effort: x.rpe == null ? null : (10 - x.rpe!).round().clamp(0, 3), drop: x.setType == 'drop', done: true),
        ],
      ));
    }
    return draft;
  }

  /// Saves the draft. [replace] is an existing session this one replaces (its XP goes with it). Returns the summary for the confirmation.
  Future<SessionSummary> save(BackfillDraft draft, {int? replace}) async {
    final written = draft.toWritten();
    if (written.isEmpty) throw StateError('Nothing to save: no set was accepted');
    if (replace != null) {
      await (_db.delete(_db.xpEvents)..where((t) => t.sessionId.equals(replace))).go();
      await (_db.delete(_db.sessions)..where((t) => t.id.equals(replace))).go();
    }
    final id = await writeSession(
      _db,
      name: draft.name,
      routineId: draft.routineId,
      startedAt: draft.start,
      endedAt: draft.end,
      source: 'logged',
      exercises: written,
    );
    final catalog = await _ref.read(catalogProvider.future);
    final summary = await _ref.read(finishServiceProvider).finish(
          sessionId: id,
          now: _ref.read(clockProvider)(),
          endedAt: draft.end,
          catalog: catalog,
          settings: _ref.read(currentSettingsProvider),
          health: null, // logged afterwards: never a new Health workout
        );
    if (draft.healthWorkoutId != null) {
      final hk = (await _ref.read(healthImportProvider).unlinked(days: 30)).where((w) => w.id == draft.healthWorkoutId).firstOrNull;
      if (hk != null) {
        await _ref.read(healthImportProvider).linkStrength(hk, id);
      } else {
        await _ref.read(healthImportProvider).recordLink(draft.healthWorkoutId!, 'strength', id);
      }
    }
    _ref.invalidate(historyProvider);
    return summary;
  }
}

final backfillProvider = Provider((ref) => BackfillService(ref));
