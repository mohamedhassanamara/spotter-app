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
