import '../../../core/domain/dates.dart';
import 'plan_models.dart';

/// Where a planned session stands.
enum PlanStatus {
  /// Today or later, not done.
  planned,

  /// Done (on its day or later: see [ScheduledSession.doneOn]).
  done,

  /// Its day passed, the plan week is not over: it stays open ("Still to do this week").
  missed,

  /// Skipped on purpose, or the week ended without it (adaptation counts it as missed).
  skipped,
}

/// A planned session on its day in the plan's Monday to Sunday weeks. The day is the day the person chose: nothing here moves it.
/// A session done on another day completes the original one ([doneOn]); the planned day then reads "Moved to Wed".
class ScheduledSession {
  const ScheduledSession({
    required this.session,
    required this.date,
    DateTime? nominal,
    this.moved = false,
    this.reason,
    this.done = false,
    this.doneOn,
    this.skipped = false,
    this.weekOver = false,
  }) : nominal = nominal ?? date;
  final PlannedSession session;

  /// The planned day.
  final DateTime date;
  final DateTime nominal;
  final bool moved;
  final String? reason;
  final bool done;

  /// The day it was done, when it was.
  final DateTime? doneOn;
  final bool skipped;

  /// Its plan week (Sunday) has passed.
  final bool weekOver;

  /// Done on a day other than the planned one.
  bool get movedAway => done && doneOn != null && doneOn != date;

  PlanStatus statusOn(DateTime today) {
    if (done) return PlanStatus.done;
    if (skipped || weekOver) return PlanStatus.skipped;
    return date.isBefore(dateOnly(today)) ? PlanStatus.missed : PlanStatus.planned;
  }

  /// Open sessions can still be done this week (missed, or planned).
  bool openOn(DateTime today) => !done && !skipped && !weekOver;
}

String dayName(DateTime d) => const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][d.weekday - 1];

/// "tomorrow", "Monday", and from a week away the date: "Mon 11 Jan".
String dayAway(DateTime d, DateTime today) {
  if (d == addDays(today, 1)) return 'tomorrow';
  if (d.isBefore(addDays(today, 7))) return dayName(d);
  return '${dayShort(d)} ${d.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]}';
}

String dayShort(DateTime d) => const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1];

/// Every planned session on its planned day, with where it stands.
///  - [completed] maps a session's key to the day it was done (any day; the plan week it belongs to does not matter);
///  - [skippedKeys] are sessions the person skipped on purpose;
///  - sessions on days before [created] (the first week of a plan made mid-week) are not part of the plan;
///  - a session whose day has passed stays open until the end of its plan week (Sunday); after that it is skipped.
List<ScheduledSession> scheduleSessions(
  CardioPlan plan, {
  required DateTime today,
  Map<String, DateTime> completed = const {},
  Set<String> skippedKeys = const {},
  DateTime? created,
}) {
  final t = dateOnly(today);
  final c = created == null ? null : dateOnly(created);
  final out = <ScheduledSession>[];
  for (final w in plan.weeks) {
    final weekEnd = dateOnly(plan.weekStart(w.index)).add(const Duration(days: 6));
    for (final s in w.sessions) {
      final date = dateOnly(plan.dateOf(s));
      final doneOn = completed[s.key];
      if (c != null && date.isBefore(c) && doneOn == null) continue;
      out.add(ScheduledSession(
        session: s,
        date: date,
        done: doneOn != null,
        doneOn: doneOn == null ? null : dateOnly(doneOn),
        moved: doneOn != null && dateOnly(doneOn) != date,
        reason: doneOn != null && dateOnly(doneOn) != date ? 'Moved to ${dayShort(doneOn)}' : null,
        skipped: skippedKeys.contains(s.key),
        weekOver: weekEnd.isBefore(t),
      ));
    }
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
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


