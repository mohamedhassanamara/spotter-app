import '../../../core/domain/dates.dart';
import 'adjustments.dart' show easyVersion;
import 'plan_models.dart';

/// A planned session placed on a real date. [moved] sessions were shifted from the plan's nominal
/// day (a leg day, a rest rule); [reason] says why, in one sentence.
class ScheduledSession {
  const ScheduledSession({required this.session, required this.date, required this.nominal, this.moved = false, this.reason, this.done = false});
  final PlannedSession session;

  /// Finished (its date is the day it was done).
  final bool done;
  final DateTime date;
  final DateTime nominal;
  final bool moved;
  final String? reason;
}

/// A lifting day the app expects, from the routine rotation and the user's habits.
class PredictedLift {
  const PredictedLift({required this.date, required this.routineId, required this.routineName, required this.isLeg, this.legSets = 0});
  final DateTime date;
  final int? routineId;
  final String routineName;
  final bool isLeg;
  final double legSets;
}

/// The plan's own days, unchanged. Phase 3 replaces this with leg-day-aware scheduling.
List<ScheduledSession> nominalSchedule(CardioPlan plan) => [
      for (final w in plan.weeks)
        for (final s in w.sessions) ScheduledSession(session: s, date: dateOnly(plan.dateOf(s)), nominal: dateOnly(plan.dateOf(s))),
    ];

/// Leg-day awareness for the scheduler.
class SchedulingRules {
  const SchedulingRules({this.legDays = const {}, this.legDayNames = const {}, this.noHardDays = const {}});

  /// Days with no cardio (leg days: predicted, actual or user-corrected).
  final Set<DateTime> legDays;

  /// "Lower" for each leg day, for the reason text.
  final Map<DateTime, String> legDayNames;

  /// Days where sprints may not be placed (the day before a leg day).
  final Set<DateTime> noHardDays;
}

String _dayName(DateTime d) => const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][d.weekday - 1];

/// Places the plan's sessions on real dates.
///
/// Per plan week: finished sessions keep their day; the rest go on the free, non-leg-day dates
/// (today or later) that stay closest to the plan's own days, evenly spread, never two sessions
/// on one day and never two hard days in a row. A session that no longer fits spills to the next
/// free non-leg day. A hard session with no safe day becomes an easy one.
///
/// [completed] maps a session's [PlannedSession.key] to the day it was done.
List<ScheduledSession> scheduleSessions(
  CardioPlan plan, {
  required DateTime today,
  SchedulingRules rules = const SchedulingRules(),
  Map<String, DateTime> completed = const {},
}) {
  final t = dateOnly(today);
  final out = <ScheduledSession>[];
  final used = <DateTime>{for (final d in completed.values) dateOnly(d)};
  final hardDates = <DateTime>[];
  bool adjacentHard(DateTime d) => hardDates.any((h) => (h.difference(d).inDays).abs() <= 1);

  for (final w in plan.weeks) {
    final ws = dateOnly(plan.weekStart(w.index));
    final pending = <PlannedSession>[];
    for (final s in w.sessions) {
      final done = completed[s.key];
      if (done != null) {
        out.add(ScheduledSession(session: s, date: dateOnly(done), nominal: dateOnly(plan.dateOf(s)), done: true));
        if (s.isHard) hardDates.add(dateOnly(done));
      } else {
        pending.add(s);
      }
    }
    if (pending.isEmpty) continue;
    final windowEnd = ws.add(const Duration(days: 6));
    if (windowEnd.isBefore(t)) {
      // A past week: what was not done stays where the plan had it (missed), untouched.
      for (final s in pending) {
        out.add(ScheduledSession(session: s, date: dateOnly(plan.dateOf(s)), nominal: dateOnly(plan.dateOf(s))));
      }
      continue;
    }
    final from = ws.isBefore(t) ? t : ws;
    final cand = <DateTime>[
      for (var d = from; !d.isAfter(windowEnd); d = d.add(const Duration(days: 1)))
        if (!rules.legDays.contains(d) && !used.contains(d)) d,
    ];
    final k = pending.length;
    final fit = cand.length >= k ? k : cand.length;
    final nominal = [for (final s in pending) dateOnly(plan.dateOf(s))];

    // Choose the best `fit` dates by cost; sessions are matched to dates in order.
    List<DateTime>? best;
    var bestCost = double.infinity;
    void rec(int i, List<DateTime> cur) {
      if (cur.length == fit) {
        var cost = 0.0;
        for (var j = 0; j < fit; j++) {
          final s = pending[j];
          final d = cur[j];
          cost += (d.difference(nominal[j]).inDays).abs();
          if (s.isHard) {
            if (adjacentHard(d)) cost += 1000;
            if (s.isSprint && rules.noHardDays.contains(d)) cost += 1000;
            for (var m = 0; m < fit; m++) {
              if (m != j && pending[m].isHard && (cur[m].difference(d).inDays).abs() <= 1) cost += 1000;
            }
          }
          if (j > 0 && cur[j].difference(cur[j - 1]).inDays == 1) cost += 0.5;
        }
        if (cost < bestCost) {
          bestCost = cost;
          best = [...cur];
        }
        return;
      }
      for (var x = i; x < cand.length; x++) {
        cur.add(cand[x]);
        rec(x + 1, cur);
        cur.removeLast();
      }
    }

    rec(0, []);
    final chosen = best ?? const <DateTime>[];
    for (var j = 0; j < pending.length; j++) {
      var s = pending[j];
      DateTime? date;
      var made = false;
      if (j < chosen.length) {
        date = chosen[j];
        final unsafe = s.isHard && (adjacentHard(date) || (s.isSprint && rules.noHardDays.contains(date)));
        if (unsafe) {
          s = easyVersion(s, 'No safe day for a hard session this week.');
          made = true;
        }
      } else {
        // Spill to the next free non-leg day after the window.
        for (var d = windowEnd.add(const Duration(days: 1)); d.isBefore(windowEnd.add(const Duration(days: 8))); d = d.add(const Duration(days: 1))) {
          if (!rules.legDays.contains(d) && !used.contains(d) && !(s.isHard && adjacentHard(d))) {
            date = d;
            break;
          }
        }
        date ??= nominal[j];
      }
      used.add(date);
      if (s.isHard) hardDates.add(date);
      final moved = date != nominal[j];
      String? reason;
      if (made) {
        reason = 'Made easy: no safe day for a hard session this week.';
      } else if (moved) {
        final blockedName = rules.legDayNames[nominal[j]];
        reason = rules.legDays.contains(nominal[j])
            ? '${blockedName ?? 'Legs'} is likely on ${_dayName(nominal[j])}, so cardio moved to ${_dayName(date)}.'
            : 'Moved to ${_dayName(date)} to keep the week balanced.';
      }
      out.add(ScheduledSession(session: s, date: date, nominal: nominal[j], moved: moved || made, reason: reason));
    }
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
}
