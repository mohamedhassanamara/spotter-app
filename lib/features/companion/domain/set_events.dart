import '../../../core/domain/training.dart';
import '../../ranks/domain/ranks.dart';
import 'companion.dart';

/// What Spotter sees when a set is ticked.
class SetOutcome {
  const SetOutcome({
    required this.set,
    this.previous,
    this.bestE1rm = 0,
    this.bodyweight = 0,
  });

  /// The set as logged (weight, reps, effort, override flags, range).
  final LoggedSet set;

  /// The matching set of the last session of this exercise.
  final LoggedSet? previous;

  /// Best valid e1RM of this exercise before this workout's set (0: none, so no PR can be claimed on a first log).
  final double bestE1rm;
  final double bodyweight;
}

/// Beat last time: same or more weight for more reps, or more weight for at least the same reps. Warm-ups and follow-ups
/// (drops, myo) never count; neither does an ego set.
bool beatLastTime(LoggedSet now, LoggedSet? prev) {
  if (prev == null || !now.isWorking || now.isWarmup || now.isDrop || now.isMyo || now.isEgoSet) return false;
  const eps = 1e-6;
  final heavier = now.weight > prev.weight + eps;
  final same = (now.weight - prev.weight).abs() <= eps;
  return (heavier && now.reps >= prev.reps) || (same && now.reps > prev.reps);
}

/// A PR: a set valid for records whose e1RM beats the best one so far (the same margin as the finish screen's PRs).
bool isPrSet(LoggedSet s, double bestE1rm, {double bodyweight = 0}) =>
    s.isValidForRecords && bestE1rm > 0 && s.e1rm(bodyweight: bodyweight) > bestE1rm + 0.05;

/// Missed the minimum: a working set (not a drop or myo) below the bottom of its range that isn't an ego set
/// (an ego set has its own, firmer line).
bool missedMinimum(LoggedSet s) => s.isWorking && !s.isFollowUp && s.belowRange && !s.isEgoSet;

/// The events of a ticked set, most important first. At most one is said; the others only decide the pose.
List<CompanionEvent> setEvents(SetOutcome o) {
  final s = o.set;
  if (s.isWarmup || !s.completed) return const [];
  return [
    if (isPrSet(s, o.bestE1rm, bodyweight: o.bodyweight)) CompanionEvent.pr,
    if (s.isEgoSet) CompanionEvent.egoSet,
    if (missedMinimum(s)) CompanionEvent.missedMinimum,
    if (s.isGoodOverride) CompanionEvent.goodOverride,
    if (beatLastTime(s, o.previous)) CompanionEvent.beatLastTime,
  ]..sort((a, b) => b.priority.compareTo(a.priority));
}

/// Reps away from the next rank at [weight] (the next set's load): the fewest reps at the prescribed effort whose scoring
/// e1RM reaches [nextE1rm], minus [plannedReps]. Null when it's out of reach in [maxExtra] reps, already reached, or unknown.
int? repsFromNextRank({
  required double? nextE1rm,
  required double weight,
  required int plannedReps,
  required int rir,
  double bodyweight = 0,
  bool bodyweightLoaded = false,
  int maxExtra = 3,
}) {
  if (nextE1rm == null || nextE1rm <= 0 || plannedReps < 1) return null;
  final load = weight + (bodyweightLoaded ? bodyweight : 0);
  if (load <= 0) return null;
  final rpe = 10.0 - rir;
  for (var extra = 0; extra <= maxExtra; extra++) {
    if (scoringE1rm(load: load, reps: plannedReps + extra, rpe: rpe) >= nextE1rm - 1e-6) return extra == 0 ? null : extra;
  }
  return null;
}
