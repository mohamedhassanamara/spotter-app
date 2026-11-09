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

/// The Apple Workout the person recorded on the Watch for a session Spotter sent at [sentAt]. The Watch workout starts some time after
/// Spotter scheduled it, so this is not a match against the session's own time: it takes the workouts of the right activity type that
/// started no earlier than [slack] before [sentAt] and overlap [sentAt]–[now], lasting at least [minShare] of [plannedSeconds]
/// ("other" / mixed cardio is accepted but ranks below an exact type); the one with the most overlap wins. Null when none fits yet.
CardioWorkout? matchWatchWorkout({
  required List<CardioWorkout> candidates,
  required DateTime sentAt,
  required DateTime now,
  required CardioModality modality,
  required int plannedSeconds,
  double minShare = 0.4,
  Duration slack = const Duration(minutes: 5),
}) {
  final exact = acceptedWorkoutTypes(modality);
  CardioWorkout? best;
  var bestScore = 0.0;
  for (final w in candidates) {
    if (w.start.isBefore(sentAt.subtract(slack))) continue;
    final isExact = exact.contains(w.type);
    if (!isExact && w.type != 'other') continue;
    final from = w.start.isAfter(sentAt) ? w.start : sentAt;
    final to = w.end.isBefore(now) ? w.end : now;
    final overlap = to.difference(from).inSeconds;
    if (overlap <= 0) continue;
    if (w.end.difference(w.start).inSeconds < plannedSeconds * minShare) continue;
    final score = overlap + (isExact ? 600 : 0);
    if (score > bestScore) {
      bestScore = score.toDouble();
      best = w;
    }
  }
  return best;
}
