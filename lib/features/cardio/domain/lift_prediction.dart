import '../../../core/domain/dates.dart';

/// A routine as the predictor sees it, in rotation order.
class RotationRoutine {
  const RotationRoutine({required this.id, required this.name, required this.isLeg, this.legSets = 0});
  final int id;
  final String name;
  final bool isLeg;
  final double legSets;
}

/// A finished lifting session.
class PastLift {
  const PastLift({required this.date, required this.routineId});
  final DateTime date;
  final int? routineId;
}

class PredictedDay {
  const PredictedDay({required this.date, required this.routine});
  final DateTime date;
  final RotationRoutine routine;
}

/// What the history says about the user's habits.
class LiftingHabits {
  const LiftingHabits({required this.sessionDays, required this.weeks, required this.typicalGap, required this.weekdayFrequency, required this.perWeek});
  final int sessionDays;
  final double weeks;

  /// Days between lifting days on average: 7 ÷ sessions per week (rounded), the user's rest pattern.
  final int typicalGap;

  /// Index 1–7 (Mon–Sun) → fraction of weeks in the window with a session that weekday.
  final Map<int, double> weekdayFrequency;
  final double perWeek;
}

abstract final class PredictionConfig {
  /// History window: the last 6 weeks (4 would also do; 6 smooths holidays).
  static const int windowDays = 42;

  /// Assumed when there is too little history.
  static const int defaultGap = 2;
  static const int minSessions = 4;

  /// Days ahead to predict.
  static const int horizonDays = 7;
}

/// Habits from the lifting days in the last [PredictionConfig.windowDays] days before [today] (inclusive).
LiftingHabits estimateHabits(List<PastLift> history, DateTime today) {
  final t = dateOnly(today);
  final from = t.subtract(const Duration(days: PredictionConfig.windowDays));
  final days = <DateTime>{
    for (final h in history)
      if (!dateOnly(h.date).isBefore(from) && !dateOnly(h.date).isAfter(t)) dateOnly(h.date),
  }.toList()
    ..sort();
  final weeks = PredictionConfig.windowDays / 7;
  final freq = {for (var d = 1; d <= 7; d++) d: days.where((x) => x.weekday == d).length / weeks};
  final perWeek = days.length / weeks;
  final gap = days.length < PredictionConfig.minSessions ? PredictionConfig.defaultGap : (7 / perWeek).round().clamp(1, 6);
  return LiftingHabits(sessionDays: days.length, weeks: weeks, typicalGap: gap, weekdayFrequency: freq, perWeek: perWeek);
}

/// Index of the routine after the last completed one in [rotation] (0 when there is no history).
int nextRotationIndex(List<RotationRoutine> rotation, List<PastLift> history) {
  if (rotation.isEmpty) return 0;
  final sorted = [...history]..sort((a, b) => b.date.compareTo(a.date));
  for (final h in sorted) {
    final i = rotation.indexWhere((r) => r.id == h.routineId);
    if (i >= 0) return (i + 1) % rotation.length;
  }
  return 0;
}

/// Predicts the next lifting days and routines.
///
/// Days: starting from the last lifting day, the next one is [LiftingHabits.typicalGap] days
/// later (±1 day: the weekday the user trains most often wins), never before today (a session
/// that is overdue is predicted for the best day from today on). Routines: the rotation order,
/// continuing after the last completed routine. [today] itself counts when the user has not lifted yet.
List<PredictedDay> predictLifting({
  required List<RotationRoutine> rotation,
  required List<PastLift> history,
  required DateTime today,
  int horizonDays = PredictionConfig.horizonDays,
}) {
  if (rotation.isEmpty) return const [];
  final t = dateOnly(today);
  final habits = estimateHabits(history, t);
  final liftDays = {for (final h in history) dateOnly(h.date)};
  final last = liftDays.where((d) => !d.isAfter(t)).fold<DateTime?>(null, (a, d) => a == null || d.isAfter(a) ? d : a);
  var ri = nextRotationIndex(rotation, history);
  final end = t.add(Duration(days: horizonDays));
  final out = <PredictedDay>[];
  // The earliest day a prediction may land on: today, unless today already had its session.
  var earliest = liftDays.contains(t) ? t.add(const Duration(days: 1)) : t;
  var cursor = last ?? t.subtract(Duration(days: habits.typicalGap));
  while (true) {
    var base = cursor.add(Duration(days: habits.typicalGap));
    if (base.isBefore(earliest)) base = earliest;
    // The best weekday within one day either side of the base (not before the earliest day).
    DateTime? best;
    var bestScore = -1.0;
    for (var off = -1; off <= 1; off++) {
      final d = base.add(Duration(days: off));
      if (d.isBefore(earliest) || d.difference(cursor).inDays < 1) continue;
      final score = (habits.weekdayFrequency[d.weekday] ?? 0) - off.abs() * 0.01;
      if (score > bestScore) {
        bestScore = score;
        best = d;
      }
    }
    best ??= base;
    if (!best.isBefore(end)) break;
    out.add(PredictedDay(date: best, routine: rotation[ri % rotation.length]));
    ri++;
    cursor = best;
    earliest = best.add(const Duration(days: 1));
  }
  return out;
}

/// Backtest: for each of the last [days] days, predict that day from the history *before* it and
/// compare the predicted leg-day flag with what happened.
class BacktestDay {
  const BacktestDay({required this.date, required this.predicted, required this.actual});
  final DateTime date;

  /// Predicted routine name for the day (null = no lifting predicted).
  final RotationRoutine? predicted;
  final RotationRoutine? actual;

  bool get predictedLeg => predicted?.isLeg ?? false;
  bool get actualLeg => actual?.isLeg ?? false;
  bool get legCorrect => predictedLeg == actualLeg;
}

List<BacktestDay> backtest({
  required List<RotationRoutine> rotation,
  required List<PastLift> history,
  required DateTime today,
  int days = 21,
}) {
  final t = dateOnly(today);
  final out = <BacktestDay>[];
  for (var i = days; i >= 1; i--) {
    final day = t.subtract(Duration(days: i));
    final before = [for (final h in history) if (dateOnly(h.date).isBefore(day)) h];
    final p = predictLifting(rotation: rotation, history: before, today: day, horizonDays: 1);
    final predicted = p.where((x) => x.date == day).firstOrNull?.routine;
    final actualLift = history.where((h) => dateOnly(h.date) == day).firstOrNull;
    final actual = actualLift == null ? null : rotation.where((r) => r.id == actualLift.routineId).firstOrNull;
    out.add(BacktestDay(date: day, predicted: predicted, actual: actual));
  }
  return out;
}
