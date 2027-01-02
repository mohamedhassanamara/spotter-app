import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/domain/dates.dart';
import 'package:spotter/features/cardio/domain/adaptation.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/plan_generator.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/domain/starting_level.dart';
import 'package:spotter/features/cardio/domain/schedule.dart';
import 'package:spotter/features/cardio/domain/session_results.dart';
import 'package:spotter/features/cardio/domain/week_report.dart';

void main() {
  final monday = DateTime(2026, 11, 30);
  const q = Questionnaire(healthGoals: {HealthGoal.generalHealth}, runAbility: RunAbility.fiveTo15, preferredWeekdays: {1, 3, 5}, equipment: Equipment(treadmill: true));
  final plan = generatePlan(PlanInput(questionnaire: q, level: 3, start: monday));
  PlannedSession s(int week, int i) => plan.weeks[week - 1].sessions[i];

  WeekSession did(PlannedSession p, {double pct = 100, double? on, double? above, SessionRating? rating, int later = 0, int? seconds}) => WeekSession(
        start: addDays(plan.dateOf(p), later).add(const Duration(hours: 18)), //
        seconds: seconds ?? (p.seconds * pct / 100).round(), key: p.key, week: p.week, planned: p, donePct: pct, onTargetPct: on, abovePct: above, rating: rating, xp: 40,
      );

  List<ScheduledSession> schedule(List<WeekSession> l, DateTime today, {Set<String> skipped = const {}}) =>
      scheduleSessions(plan, today: today, completed: {for (final x in l) if (x.key != null && x.donePct >= 50) x.key!: dateOnly(x.start)}, skippedKeys: skipped);

  WeekReport report(int week, List<WeekSession> l, DateTime today, {List<DatedValue> vo2 = const [], List<DatedValue> rest = const [], List<String> changes = const [], List<FinishedCardio> history = const []}) =>
      buildWeekReport(plan: plan, index: week, scheduled: schedule(l, today), today: today, sessions: l, vo2: vo2, restingHr: rest, changes: changes, history: history);

  test('a report is there once nothing is open any more, and goes with the first session of the new week', () {
    final two = [did(s(1, 0)), did(s(1, 1))], friday = addDays(monday, 4), next = addDays(monday, 7);
    expect(reportWeek(plan, schedule(two, friday), friday), isNull, reason: 'one is still to do');
    expect(reportWeek(plan, schedule(two, friday, skipped: {s(1, 2).key}), friday), 1, reason: 'skipped: nothing left');
    expect(reportWeek(plan, schedule([...two, did(s(1, 2))], friday), friday), 1);
    expect(reportWeek(plan, schedule(two, next), next), 1, reason: 'Sunday has passed');
    expect(reportWeek(plan, schedule([...two, did(s(2, 0))], next), next), isNull, reason: 'the new week is under way');
    expect(reportWeek(plan, schedule(const [], next), next), isNull, reason: 'nothing done is nothing to report');
  });

  test('a clean week: only praise it earned, and what comes', () {
    final r = report(1, [for (var i = 0; i < 3; i++) did(s(1, i), on: 80, above: 5, rating: SessionRating.justRight)], addDays(monday, 4));
    expect((r.done, r.planned, r.onTargetPct, r.xp, r.adjusts), (3, 3, 80, 120, true));
    expect(r.good, ['You did all 3 sessions.', 'Your heart rate was on target 80% of the time.', 'No session felt too hard.']);
    expect(r.wrong, isEmpty);
    expect(r.gains, isEmpty, reason: 'there is no week before it');
    expect(r.upcoming.first, startsWith('3 sessions, '));
    expect(r.next, hasLength(3));
  });

  test('what went wrong is one line a session, the most telling one', () {
    final l = [did(s(1, 0), on: 40, above: 45, rating: SessionRating.hard), did(s(1, 1), pct: 30)];
    final r = report(1, l, addDays(monday, 7));
    expect((r.done, r.planned), (1, 3));
    expect(r.good, ['You did 1 of 3 sessions.']);
    expect(r.wrong, hasLength(3));
    expect(r.wrong[0], startsWith('Friday’s '));
    expect(r.wrong[1], startsWith('Your heart rate was above the range for 45% of Monday’s session.'));
    expect(r.wrong[2], 'Wednesday’s session stopped at 30%, too early to count as done.');
  });

  test('cut short, then done after all: no complaint, and moving it is said', () {
    final r = report(1, [did(s(1, 0), pct: 30), did(s(1, 0), later: 1), did(s(1, 1)), did(s(1, 2))], addDays(monday, 4));
    expect(r.wrong, isEmpty);
    expect(r.good, contains('You missed Monday and made up for it on Tuesday.'));
  });

  test('gains against the weeks before, and the body only with enough readings', () {
    final l = [
      for (var i = 0; i < 3; i++) did(s(1, i), seconds: 1200),
      for (var i = 0; i < 3; i++) did(s(2, i), seconds: 1500),
      WeekSession(start: addDays(monday, 12), seconds: 1800),
    ];
    final w2 = addDays(monday, 7);
    List<DatedValue> rest(double a, double b, int n) => [for (var i = 0; i < n; i++) ...[DatedValue(addDays(monday, i), a), DatedValue(addDays(w2, i), b)]];
    final r = report(2, l, addDays(w2, 5), vo2: [DatedValue(monday, 41), DatedValue(addDays(w2, 2), 41.6)], rest: rest(60, 58, 4));
    expect(r.gains, containsAll(['Your longest session so far: 30 min.', '45 min more cardio than the week before.', 'VO2 max up 0.6, to 41.6.', 'Resting heart rate down 2 bpm, to 58.']));
    expect(r.good, contains('You did an extra session outside the plan, 30 min.'));
    final bad = report(2, l, addDays(w2, 5), vo2: [DatedValue(monday, 41), DatedValue(addDays(w2, 2), 40.2)], rest: rest(58, 61, 4));
    expect(bad.wrong, ['VO2 max down 0.8, to 40.2.', 'Resting heart rate up 3 bpm, to 61. Sleep and rest bring it down.']);
    expect(report(2, l, addDays(w2, 5), rest: rest(60, 50, 2)).gains.where((g) => g.contains('Resting')), isEmpty);
  });

  test('why next week is as it is: a forecast before Monday, the stored reasons after it', () {
    final l = [for (var i = 0; i < 3; i++) did(s(1, i), rating: SessionRating.hard)];
    final h = [FinishedCardio(planKey: s(1, 2).key, week: 1, date: addDays(monday, 4), type: s(1, 2).type, modality: s(1, 2).modality, completionPct: 100, rating: SessionRating.hard)];
    expect(report(1, l, addDays(monday, 4), history: h, changes: ['x']).changes, ['You rated your last session hard, so you repeat it before moving on.']);
    final after = report(1, l, addDays(monday, 7), history: h, changes: ['x']);
    expect((after.changes.single, after.adjusts), ('x', false));
  });

  test('the last week has nothing after it', () {
    final n = plan.weeks.length, l = [for (final p in plan.weeks.last.sessions) did(p)];
    final r = report(n, l, addDays(plan.weekStart(n), 6));
    expect((r.isLast, r.upcoming.length, r.next.length, r.adjusts), (true, 0, 0, false));
  });
}
