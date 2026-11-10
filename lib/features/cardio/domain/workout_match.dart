import '../data/cardio_health_source.dart';
import 'modality.dart';

/// Which Health workout types can be the session on [modality] (the person starts a normal workout on the Watch; its type is what they chose there).
Set<String> acceptedWorkoutTypes(CardioModality m) => switch (m) {
      CardioModality.outdoorRun || CardioModality.treadmill => {'running', 'walking', 'hiking'},
      CardioModality.bike => {'cycling'},
      CardioModality.elliptical => {'elliptical'},
      CardioModality.stairMachine => {'stairs'},
    };

/// The Apple Workout that was the Watch's recording of this session: the one that overlaps the session's time the most (at least
/// [minOverlap] of the session) and whose type fits the machine ("other" / mixed cardio is accepted but ranks below an exact type).
/// Null when none fits. [candidates] are cardio workouts read from Health around the session.
CardioWorkout? matchAppleWorkout({
  required List<CardioWorkout> candidates,
  required DateTime start,
  required DateTime end,
  required CardioModality modality,
  double minOverlap = 0.5,
}) {
  final length = end.difference(start).inMilliseconds;
  if (length <= 0) return null;
  final exact = acceptedWorkoutTypes(modality);
  CardioWorkout? best;
  var bestScore = 0.0;
  for (final w in candidates) {
    final from = w.start.isAfter(start) ? w.start : start;
    final to = w.end.isBefore(end) ? w.end : end;
    final overlap = to.difference(from).inMilliseconds;
    if (overlap <= 0) continue;
    final ratio = overlap / length;
    if (ratio < minOverlap) continue;
    final isExact = exact.contains(w.type);
    final isOther = w.type == 'other';
    if (!isExact && !isOther) continue;
    // A workout much longer than the session (a long walk that happened to include it) is a weaker match.
    final wLen = w.end.difference(w.start).inMilliseconds;
    final tightness = wLen <= 0 ? 0.0 : (length / wLen).clamp(0.0, 1.0);
    final score = ratio + (isExact ? 0.2 : 0) + tightness * 0.1;
    if (score > bestScore) {
      bestScore = score;
      best = w;
    }
  }
  return best;
}

/// The Health workouts that can be the recording of a session sent to the Watch: the right activity type for the machine ("other" is accepted
/// but ranks below an exact type), not linked to a Spotter session yet, overlapping the window the person did it in ([windowStart] to [windowEnd]:
/// from their "starting now" tap, or the session's day), and at least [minShare] as long as the session. Best fit first: an exact type, then the
/// one that starts closest to the window's start.
List<HealthWorkout> matchHealthWorkouts({
  required List<HealthWorkout> candidates,
  required Set<String> linked,
  required CardioModality modality,
  required DateTime windowStart,
  required DateTime windowEnd,
  int plannedSeconds = 0,
  double minShare = 0.4,
  Duration slack = const Duration(minutes: 5),
}) {
  final exact = acceptedWorkoutTypes(modality);
  final fit = <(HealthWorkout, bool)>[];
  for (final w in candidates) {
    if (linked.contains(w.id) || w.isStrength) continue;
    final isExact = exact.contains(w.type);
    if (!isExact && w.type != 'other') continue;
    if (w.end.isBefore(windowStart.subtract(slack)) || w.start.isAfter(windowEnd)) continue;
    if (w.end.difference(w.start).inSeconds < plannedSeconds * minShare) continue;
    fit.add((w, isExact));
  }
  fit.sort((a, b) {
    if (a.$2 != b.$2) return a.$2 ? -1 : 1;
    return a.$1.start.difference(windowStart).abs().compareTo(b.$1.start.difference(windowStart).abs());
  });
  return [for (final f in fit) f.$1];
}
