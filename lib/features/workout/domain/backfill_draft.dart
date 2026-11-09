import '../data/session_writer.dart';

/// A set in the "log a workout afterwards" grid. Prefilled with the suggestion and not done; ✓ accepts it as it is.
class DraftSet {
  DraftSet({required this.warmup, required this.weight, required this.reps, this.effort, this.drop = false, this.done = false});
  bool warmup;
  bool drop;
  double weight;
  int reps;

  /// Reps in reserve: 0 = failure, 1, 2, 3 = "3+"; null = not rated.
  int? effort;
  bool done;

  DraftSet copy() => DraftSet(warmup: warmup, weight: weight, reps: reps, effort: effort, drop: drop, done: done);
}

class DraftExercise {
  DraftExercise({
    required this.exerciseId,
    required this.name,
    this.routineExerciseId,
    this.superset,
    this.repMin = 6,
    this.repMax = 10,
    this.rest = 120,
    this.rir = 2,
    this.suggestedWeight,
    this.suggestedReps,
    required this.sets,
  });
  String exerciseId;
  String name;
  int? routineExerciseId;
  int? superset;
  int repMin, repMax, rest, rir;
  double? suggestedWeight;
  int? suggestedReps;
  List<DraftSet> sets;

  /// From the plan the phone would make for the exercise (the maps the Watch snapshot carries).
  factory DraftExercise.fromPlan(Map<String, Object?> j) {
    final rir = (j['rir'] as num?)?.toInt() ?? 2;
    final sets = <DraftSet>[
      for (final w in (j['warmups'] as List? ?? const []).cast<Map<String, Object?>>()) DraftSet(warmup: true, weight: (w['w']! as num).toDouble(), reps: (w['r']! as num).toInt()),
      for (final s in (j['sets'] as List? ?? const []).cast<Map<String, Object?>>()) DraftSet(warmup: false, weight: (s['w']! as num).toDouble(), reps: (s['r']! as num).toInt(), effort: ((s['rir'] as num?)?.toInt() ?? rir).clamp(0, 3)),
    ];
    final first = (j['sets'] as List? ?? const []).cast<Map<String, Object?>>().firstOrNull;
    return DraftExercise(
      exerciseId: j['exerciseId']! as String,
      name: j['name']! as String,
      routineExerciseId: (j['id'] as num?)?.toInt(),
      superset: (j['superset'] as num?)?.toInt(),
      repMin: (j['repMin'] as num?)?.toInt() ?? 6,
      repMax: (j['repMax'] as num?)?.toInt() ?? 10,
      rest: (j['rest'] as num?)?.toInt() ?? 120,
      rir: rir,
      suggestedWeight: (first?['w'] as num?)?.toDouble(),
      suggestedReps: (first?['r'] as num?)?.toInt(),
      sets: sets,
    );
  }

  /// Another working set like the last one.
  void addSet() {
    final last = sets.lastWhere((s) => !s.warmup && !s.drop, orElse: () => sets.isEmpty ? DraftSet(warmup: false, weight: 0, reps: repMin) : sets.last);
    sets.add(DraftSet(warmup: false, weight: last.weight, reps: last.reps, effort: last.effort));
  }
}

class BackfillDraft {
  BackfillDraft({required this.start, this.durationMin = 60, this.name = 'Workout', this.routineId, List<DraftExercise>? exercises, this.healthWorkoutId})
      : exercises = exercises ?? [];
  DateTime start;
  int durationMin;
  String name;
  int? routineId;
  final List<DraftExercise> exercises;

  /// A Health workout this one was made from (linked on save).
  String? healthWorkoutId;

  DateTime get end => start.add(Duration(minutes: durationMin));

  /// Done working sets across the draft (what makes it worth saving).
  int get doneWorkingSets => exercises.fold(0, (a, e) => a + e.sets.where((s) => s.done && !s.warmup && !s.drop).length);

  /// Marks every set as accepted.
  void acceptAll() {
    for (final e in exercises) {
      for (final s in e.sets) {
        s.done = true;
      }
    }
  }

  /// The sets that were accepted, spread evenly over the workout's time (the person did not note the minute of each set).
  List<WrittenExercise> toWritten() {
    final done = [for (final e in exercises) (e, [for (final s in e.sets) if (s.done) s])]..removeWhere((x) => x.$2.isEmpty);
    final total = done.fold(0, (a, x) => a + x.$2.length);
    final step = Duration(milliseconds: durationMin * 60000 ~/ (total + 1));
    var n = 0;
    return [
      for (final (e, sets) in done)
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
          sets: [
            for (final s in sets)
              WrittenSet(warmup: s.warmup, weight: s.weight, reps: s.reps, rpe: s.effort == null || s.warmup ? null : (10 - s.effort!).toDouble(), drop: s.drop, at: start.add(step * ++n)),
          ],
        ),
    ];
  }
}
