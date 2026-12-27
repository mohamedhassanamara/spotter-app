import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../coach/domain/guardrail.dart';

/// A set to write into a finished session.
class WrittenSet {
  const WrittenSet({required this.warmup, required this.weight, required this.reps, this.rpe, this.drop = false, required this.at});
  final bool warmup;
  final double weight;
  final int reps;
  final double? rpe;
  final bool drop;
  final DateTime at;
}

class WrittenExercise {
  const WrittenExercise({
    required this.exerciseId,
    this.routineExerciseId,
    this.superset,
    this.suggestedWeight,
    this.suggestedReps,
    this.repMin = 6,
    this.repMax = 10,
    this.rest = 120,
    this.rir = 2,
    this.displayName,
    required this.sets,
  });
  final String exerciseId;
  final int? routineExerciseId;
  final int? superset;
  final double? suggestedWeight;
  final int? suggestedReps;
  final int repMin, repMax, rest, rir;
  final String? displayName;
  final List<WrittenSet> sets;
}

const _guardrail = Guardrail();

/// Writes a workout that already happened (from the Watch, or logged afterwards) as a normal session with completed sets. It is left
/// 'active' for `FinishService.finish` to close, so the same pipeline (XP, PRs, ranks, streak) runs for every source.
Future<int> writeSession(
  AppDatabase db, {
  required String name,
  int? routineId,
  required DateTime startedAt,
  required DateTime endedAt,
  required String source,
  String? externalId,
  required List<WrittenExercise> exercises,
}) =>
    db.transaction(() async {
      final id = await db.into(db.sessions).insert(SessionsCompanion.insert(
            name: name,
            routineId: Value(routineId),
            startedAt: startedAt,
            endedAt: Value(endedAt),
            source: Value(source),
            externalId: Value(externalId),
          ));
      var pos = 0;
      for (final e in exercises) {
        if (e.sets.isEmpty) continue;
        final ex = await db.into(db.sessionExercises).insert(SessionExercisesCompanion.insert(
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
              displayName: Value(e.displayName),
              routineExerciseId: Value(e.routineExerciseId),
              supersetGroup: Value(e.superset),
            ));
        var sp = 0;
        for (final s in e.sets) {
          final working = !s.warmup && !s.drop;
          await db.into(db.workoutSets).insert(WorkoutSetsCompanion.insert(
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
