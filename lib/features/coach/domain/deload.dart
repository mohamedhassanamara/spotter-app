import '../../../core/domain/dates.dart';
import '../../../core/domain/history.dart';
import '../../readiness/domain/readiness.dart';

/// Why a deload week is suggested. Never applied on its own: the lifter accepts or dismisses it.
class DeloadAdvice {
  const DeloadAdvice({required this.stalled, required this.redStreak});

  /// Names of the exercises that stalled or regressed this week.
  final List<String> stalled;

  /// Readiness was Red for three days in a row.
  final bool redStreak;

  String get reason => [
        if (stalled.length >= DeloadAdvisor.stalledExercises) '${stalled.length} exercises stalled or went backwards this week (${stalled.take(4).join(', ')}${stalled.length > 4 ? '…' : ''})',
        if (redStreak) 'readiness has been Red for ${DeloadAdvisor.redDays} days in a row',
      ].join(' and ');
}

/// Detects when a deload week is worth suggesting.
///
/// A suggestion (never an automatic change) comes when [stalledExercises] or more exercises stall or regress in the same week, or readiness
/// is Red [redDays] days in a row. A deload week the lifter accepts runs the exercises at about 85–90 % of the last weight, stopping 3–4
/// reps before failure, and those sessions are not a base for progression (see `SuggestionEngine.deloadFactor`).
abstract final class DeloadAdvisor {
  static const int stalledExercises = 3;
  static const int redDays = 3;

  /// After a deload week (or a dismissal) nothing is suggested for this long.
  static const Duration cooldown = Duration(days: 21);

  /// The week looked at: the last 7 days.
  static const Duration window = Duration(days: 7);

  /// [redStreakBands]: readiness band of the most recent days, newest last (a null is a day without data).
  static DeloadAdvice? advise({
    required TrainingHistory history,
    required DateTime now,
    List<ReadinessBand?> redStreakBands = const [],
    DateTime? quietUntil,
  }) {
    if (quietUntil != null && now.isBefore(quietUntil)) return null;
    final from = now.subtract(window);
    final stalled = <String>[];
    for (final id in history.exerciseIds) {
      final logs = [for (final l in history.logsFor(id)) if (l.hasWorkingSets && !l.techniqueDay && !l.startsLighter) l];
      if (logs.length < 2) continue;
      final latest = logs.last;
      if (latest.date.isBefore(from) || latest.date.isAfter(now)) continue;
      final previous = logs[logs.length - 2];
      // Progress: a heavier set 1, or the same weight for more reps, or a higher best e1RM.
      final s1 = latest.workingSets.first, p1 = previous.workingSets.first;
      final heavier = s1.weight > p1.weight + 0.01;
      final moreReps = (s1.weight - p1.weight).abs() <= 0.01 && s1.reps > p1.reps;
      final better = latest.bestE1rm() > previous.bestE1rm() + 0.01;
      if (!(heavier || moreReps || better)) stalled.add(_name(history, id));
    }
    final last = redStreakBands.length >= redDays ? redStreakBands.sublist(redStreakBands.length - redDays) : const <ReadinessBand?>[];
    final red = last.length == redDays && last.every((b) => b == ReadinessBand.red);
    if (stalled.length < stalledExercises && !red) return null;
    return DeloadAdvice(stalled: stalled, redStreak: red);
  }

  static String _name(TrainingHistory h, String id) {
    for (final s in h.sessions.reversed) {
      for (final e in s.exercises) {
        if (e.exerciseId == id) return e.name;
      }
    }
    return id;
  }

  /// The deload week that starts on [start] ends this day.
  static DateTime weekEnd(DateTime start) => addDays(dateOnlyOf(start), 7);

  static DateTime dateOnlyOf(DateTime d) => DateTime(d.year, d.month, d.day);

}
