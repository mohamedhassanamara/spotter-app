import 'dart:math' as math;

import '../../../core/domain/dates.dart';
import '../../../core/domain/history.dart';

/// Where a lift is heading: the best e1RM of the last four weeks against the four weeks before.
enum LiftDirection {
  up('Going up'),
  steady('Steady'),
  down('Slipping'),

  /// Trained lately, with nothing in the four weeks before to compare with.
  fresh('New'),

  /// Not trained in the last four weeks.
  resting('Not lately');

  const LiftDirection(this.label);
  final String label;
}

class LiftTrend {
  const LiftTrend({required this.direction, required this.now, required this.best, this.change});
  final LiftDirection direction;

  /// Best e1RM of the last four weeks; of the last session when there was none.
  final double now;

  /// Best e1RM ever.
  final double best;

  /// Fraction gained over the four weeks before (0.03 = 3 %); null when there is nothing to compare.
  final double? change;

  bool get isBest => now > 0 && now >= best - 1e-6;
}

/// A change under this is the usual wobble between two days, not a direction.
const double steadyWithin = 0.01;
const int trendWindowDays = 28;

/// [points]: (day, best valid e1RM) of every session, oldest first.
LiftTrend liftTrend(List<(DateTime, double)> points, DateTime now) {
  final valid = [for (final p in points) if (p.$2 > 0) p];
  if (valid.isEmpty) return const LiftTrend(direction: LiftDirection.resting, now: 0, best: 0);
  final today = dateOnly(now);
  final recentFrom = addDays(today, -(trendWindowDays - 1)), priorFrom = addDays(recentFrom, -trendWindowDays);
  var recent = 0.0, prior = 0.0, best = 0.0;
  for (final (at, v) in valid) {
    final d = dateOnly(at);
    best = math.max(best, v);
    if (!d.isBefore(recentFrom)) {
      recent = math.max(recent, v);
    } else if (!d.isBefore(priorFrom)) {
      prior = math.max(prior, v);
    }
  }
  if (recent == 0) return LiftTrend(direction: LiftDirection.resting, now: valid.last.$2, best: best);
  if (prior == 0) return LiftTrend(direction: LiftDirection.fresh, now: recent, best: best);
  final change = recent / prior - 1;
  return LiftTrend(
    direction: change > steadyWithin ? LiftDirection.up : (change < -steadyWithin ? LiftDirection.down : LiftDirection.steady),
    now: recent,
    best: best,
    change: change,
  );
}

/// What was lifted in one week (Monday first).
class WeekTotals {
  const WeekTotals({required this.start, this.sessions = 0, this.sets = 0, this.volume = 0, this.minutes = 0});
  final DateTime start;
  final int sessions, sets;
  final double volume;
  final int minutes;
}

/// The last [weeks] weeks up to the one [now] is in, oldest first; a week without training is there with zeros.
List<WeekTotals> weekTotals(TrainingHistory history, DateTime now, {int weeks = 12}) {
  final last = weekStart(dateOnly(now));
  WeekTotals week(DateTime start) {
    final s = history.inWeek(start).toList();
    return WeekTotals(
      start: start,
      sessions: s.length,
      sets: s.fold(0, (a, x) => a + x.workingSets.length),
      volume: s.fold(0, (a, x) => a + x.volume),
      minutes: s.fold(0, (a, x) => a + x.duration.inMinutes),
    );
  }

  return [for (var i = weeks - 1; i >= 0; i--) week(addDays(last, -7 * i))];
}
