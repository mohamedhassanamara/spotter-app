import 'cardio_goal.dart';
import 'plan_models.dart';

/// XP for cardio: easy minutes count a little, hard minutes more. Calibrated against lifting (10 XP per working set, a typical
/// session 15–25 sets = 150–250 XP): a 30 min easy session earns 180 and a 45 min one 285, a hard 40 min session more.
const Map<int, int> cardioXpPerMinute = {1: 4, 2: 7, 3: 10, 4: 13, 5: 16};

/// Bonus for finishing the goal event.
const int goalEventXp = 150;

int cardioXp(Map<int, double> zoneMinutes, {bool goalEvent = false}) {
  var xp = 0.0;
  for (final e in zoneMinutes.entries) {
    xp += e.value * (cardioXpPerMinute[e.key] ?? 0);
  }
  return xp.round() + (goalEvent ? goalEventXp : 0);
}

/// The longest stretch of continuous running in [s] in minutes (run segments, or steady/work blocks on a running machine).
double longestContinuousRunMinutes(PlannedSession s, double completionPct) {
  if (!s.modality.isRunning || completionPct < 90) return 0;
  var best = 0;
  for (final x in s.steps) {
    final isRun = x.label == 'run' || (x.kind == StepKind.steady && x.zone >= 2) || x.label == 'goal effort';
    if (isRun && x.seconds > best) best = x.seconds;
  }
  return best / 60;
}

/// Distance in km a goal event stands for (its title names the goal: "Goal event: your 5K").
double? goalEventKm(String? title) {
  if (title == null) return null;
  for (final g in RaceGoal.values.reversed) {
    if (title.contains(g.label)) return g.km;
  }
  return null;
}

/// Phases whose weeks are all over and mostly done (≥ 80 % of their sessions finished).
int phasesCompleted({required List<PlanPhase> phases, required CardioPlan plan, required Set<String> doneKeys, required DateTime today}) {
  var n = 0;
  for (final p in phases) {
    final weeks = [for (final w in plan.weeks) if (w.index >= p.firstWeek && w.index <= p.lastWeek) w];
    if (weeks.isEmpty) continue;
    final end = plan.weekStart(p.lastWeek).add(const Duration(days: 7));
    if (end.isAfter(today)) continue;
    final planned = weeks.fold<int>(0, (a, w) => a + w.sessions.length);
    final done = weeks.fold<int>(0, (a, w) => a + w.sessions.where((s) => doneKeys.contains(s.key)).length);
    if (planned > 0 && done / planned >= 0.8) n++;
  }
  return n;
}
