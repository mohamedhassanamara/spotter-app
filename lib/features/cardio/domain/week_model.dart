import '../../../core/domain/dates.dart';
import 'plan_models.dart';
import 'schedule.dart';

/// One day of a plan week: the chosen days carry their session, every other day is rest.
class WeekDay {
  const WeekDay({required this.date, this.session});
  final DateTime date;
  final ScheduledSession? session;
  bool get isRest => session == null;
}

/// A plan week, Monday to Sunday, always seven days.
class WeekModel {
  const WeekModel({required this.index, required this.total, required this.phase, required this.start, required this.days});
  final int index;
  final int total;
  final String phase;
  final DateTime start;
  final List<WeekDay> days;

  Iterable<ScheduledSession> get sessions => [for (final d in days) ?d.session];
  int get plannedCount => sessions.length;
  int get doneCount => sessions.where((s) => s.done).length;
  int get plannedMinutes => sessions.fold(0, (a, s) => a + s.session.minutes);
  int get doneMinutes => sessions.where((s) => s.done).fold(0, (a, s) => a + s.session.minutes);
}

int currentWeekIndex(CardioPlan plan, DateTime today) => (dateOnly(today).difference(plan.start).inDays ~/ 7 + 1).clamp(1, plan.weeks.length);

/// Week [index] (1-based) of [plan] with every session on its planned day.
WeekModel weekModel(CardioPlan plan, List<ScheduledSession> all, int index) {
  final w = plan.weeks[index - 1];
  final start = dateOnly(plan.weekStart(index));
  final byDate = {for (final s in all) if (s.session.week == index) s.date: s};
  return WeekModel(
    index: index,
    total: plan.weeks.length,
    phase: w.phase,
    start: start,
    days: [for (var i = 0; i < 7; i++) WeekDay(date: DateTime(start.year, start.month, start.day + i), session: byDate[DateTime(start.year, start.month, start.day + i)])],
  );
}

/// Progress over the whole plan: sessions done and planned, and the minutes done.
({int done, int planned, int minutes}) planProgress(List<ScheduledSession> all) => (
      done: all.where((s) => s.done).length,
      planned: all.length,
      minutes: all.where((s) => s.done).fold(0, (a, s) => a + s.session.minutes),
    );

String formatMinutes(int m) => m >= 60 ? '${m ~/ 60} h ${(m % 60).toString().padLeft(2, '0')} min' : '$m min';
