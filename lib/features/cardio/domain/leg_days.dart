import '../../../core/domain/muscles.dart';

/// Muscles that count as "legs" for leg-day detection.
const legMuscles = <Muscle>[Muscle.quadriceps, Muscle.hamstrings, Muscle.glutes, Muscle.calves, Muscle.adductors, Muscle.abductors];

/// Default threshold: a routine with at least this many weighted leg sets is a leg day.
const defaultLegSetThreshold = 8.0;

/// One routine exercise as the leg-set count sees it.
class LegSetInput {
  const LegSetInput({required this.exerciseId, required this.sets, required this.targets});
  final String exerciseId;

  /// Working sets (warm-ups are not part of a routine template).
  final int sets;
  final MuscleTargets targets;
}

/// Weighted leg working sets: every working set contributes its exercise's contribution weights
/// for quads, hamstrings, glutes, calves, adductors and abductors (the existing exercise →
/// muscle contributions), summed. A back squat (quads 1.0, glutes 0.7, …) adds more per set than a
/// leg extension (quads 1.0).
double weightedLegSets(Iterable<LegSetInput> exercises) {
  var total = 0.0;
  for (final e in exercises) {
    var perSet = 0.0;
    for (final m in legMuscles) {
      perSet += e.targets.weights[m] ?? 0;
    }
    total += perSet * e.sets;
  }
  return total;
}

bool isLegDay(double legSets, {double threshold = defaultLegSetThreshold}) => legSets >= threshold;

/// "Lower: 13 leg sets ≥ 8" / "Push: 0 leg sets < 8".
String legDayLabel(String routineName, double legSets, {double threshold = defaultLegSetThreshold}) {
  String n(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
  return '$routineName: ${n(legSets)} leg sets ${legSets >= threshold ? '≥' : '<'} ${n(threshold)}';
}
