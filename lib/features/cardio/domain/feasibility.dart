import 'cardio_goal.dart';
import 'plan_generator.dart' show minWeeksFor, planLengthRange;
import 'starting_level.dart';

class Feasibility {
  const Feasibility({required this.feasible, required this.minWeeks, required this.maxWeeks, required this.weeksAvailable, required this.message, this.proposedDate, this.intermediateGoal, this.tight = false});
  final bool feasible;

  /// Best case (every week goes well) and nominal length.
  final int minWeeks;
  final int maxWeeks;

  /// Feasible only if you adapt well every week.
  final bool tight;

  String get lengthText => minWeeks == maxWeeks ? 'about $minWeeks weeks' : 'about $minWeeks–$maxWeeks weeks, depending on how you adapt';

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
  final r = planLengthRange(goal, level, runAbility, sessionsPerWeek);
  final lo = r.lo, hi = r.hi;
  if (targetDate == null) {
    return Feasibility(feasible: true, minWeeks: lo, maxWeeks: hi, weeksAvailable: null, message: 'No date set: from your level the plan takes ${lo == hi ? 'about $lo weeks' : 'about $lo–$hi weeks, depending on how you adapt'}.');
  }
  final available = (DateTime.utc(targetDate.year, targetDate.month, targetDate.day).difference(DateTime.utc(start.year, start.month, start.day)).inDays / 7).ceil();
  if (available >= lo) {
    final tight = available < hi;
    return Feasibility(
      feasible: true,
      tight: tight,
      minWeeks: lo,
      maxWeeks: hi,
      weeksAvailable: available,
      message: tight
          ? '$available weeks is possible but tight: your level needs about $lo–$hi for the ${goal.label}, so every week has to go well.'
          : '$available weeks is enough: your level needs about $lo–$hi for the ${goal.label}.',
    );
  }
  RaceGoal? alt;
  for (final g in RaceGoal.values.reversed) {
    if (g.index >= goal.index) continue;
    if (minWeeksFor(g, level, runAbility, sessionsPerWeek, fast: true) <= available) {
      alt = g;
      break;
    }
  }
  final proposed = DateTime(start.year, start.month, start.day + hi * 7);
  return Feasibility(
    feasible: false,
    minWeeks: lo,
    maxWeeks: hi,
    weeksAvailable: available,
    proposedDate: proposed,
    intermediateGoal: alt,
    message: 'From your current level the ${goal.label} needs about $lo–$hi weeks of safe progression, and you have $available. '
        '${alt == null ? '' : 'The ${alt.label} fits in that time. '}'
        'A realistic date for the ${goal.label} is the week of ${_d(proposed)}.',
  );
}

String _d(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
