import '../../cardio/data/cardio_health_source.dart';
import '../../cardio/domain/cardio_config.dart';

/// Workouts that can be imported: the last [days] days, any type except strength training, not imported before, not ignored, and not written by
/// Spotter itself. Newest first.
List<HealthWorkout> importableWorkouts(
  List<HealthWorkout> all, {
  required DateTime now,
  required Set<String> imported,
  Set<String> hidden = const {},
  Set<String> ownSources = const {},
  int days = CardioConfig.importWindowDays,
}) {
  final from = now.subtract(Duration(days: days));
  return [
    for (final w in all)
      if (!w.isStrength &&
          !w.start.isBefore(from) &&
          !w.start.isAfter(now) &&
          !imported.contains(w.id) &&
          !hidden.contains(w.id) &&
          !ownSources.contains(w.source) &&
          w.minutes >= 1)
        w,
  ]..sort((a, b) => b.start.compareTo(a.start));
}
