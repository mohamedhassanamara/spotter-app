import 'cardio_goal.dart';
import 'plan_generator.dart' show minWeeksFor;
import 'starting_level.dart';

class Feasibility {
  const Feasibility({required this.feasible, required this.minWeeks, required this.weeksAvailable, required this.message, this.proposedDate, this.intermediateGoal});
  final bool feasible;
  final int minWeeks;

  /// Null when there is no target date.
  final int? weeksAvailable;
  final String message;
  final DateTime? proposedDate;

  /// A smaller goal that does fit before the target date.
  final RaceGoal? intermediateGoal;
}

/// Is [targetDate] realistic for [goal] from [level]? Minimum = weeks to reach continuous
/// running under the load rule (simulated) + [PlanConfig.buildWeeksAfterReady].
Feasibility checkFeasibility({
  required RaceGoal goal,
  required int level,
  required RunAbility runAbility,
  required int sessionsPerWeek,
  required DateTime start,
  DateTime? targetDate,
}) {
  final min = minWeeksFor(goal, level, runAbility, sessionsPerWeek);
  if (targetDate == null) {
    return Feasibility(feasible: true, minWeeks: min, weeksAvailable: null, message: 'No date set: the plan takes $min weeks from your level.');
  }
  final available = (DateTime(targetDate.year, targetDate.month, targetDate.day).difference(DateTime(start.year, start.month, start.day)).inDays / 7).ceil();
  if (available >= min) {
    return Feasibility(feasible: true, minWeeks: min, weeksAvailable: available, message: '$available weeks is enough: your level needs at least $min for the ${goal.label}.');
  }
  RaceGoal? alt;
  for (final g in RaceGoal.values.reversed) {
    if (g.index >= goal.index) continue;
    if (minWeeksFor(g, level, runAbility, sessionsPerWeek) <= available) {
      alt = g;
      break;
    }
  }
  final proposed = DateTime(start.year, start.month, start.day + min * 7);
  return Feasibility(
    feasible: false,
    minWeeks: min,
    weeksAvailable: available,
    proposedDate: proposed,
    intermediateGoal: alt,
    message: 'From your current level the ${goal.label} needs at least $min weeks of safe progression, and you have $available. '
        '${alt == null ? '' : 'The ${alt.label} fits in that time. '}'
        'A realistic date for the ${goal.label} is the week of ${_d(proposed)}.',
  );
}

String _d(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
