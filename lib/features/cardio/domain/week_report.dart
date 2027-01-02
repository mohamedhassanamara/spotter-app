import 'dart:math' as math;

import '../../../core/domain/dates.dart';
import 'adaptation.dart';
import 'plan_models.dart';
import 'schedule.dart';
import 'session_results.dart';
import 'session_text.dart';
import 'week_model.dart';

/// What the week report needs of one recorded session.
class WeekSession {
  const WeekSession({required this.start, required this.seconds, this.key, this.week, this.planned, this.donePct = 100, this.onTargetPct, this.abovePct, this.rating, this.xp = 0});
  final DateTime start;
  final int seconds;

  /// Its session in the plan; null for one outside it.
  final String? key;
  final int? week;
  final PlannedSession? planned;
  final double donePct;
  final double? onTargetPct, abovePct;
  final SessionRating? rating;
  final int xp;
}

abstract final class ReportConfig {
  /// Time in the range that is worth praise, and too little of it.
  static const double onTarget = 70, offTarget = 50;

  /// Above, or below, the range for more than this share of a session is worth a word.
  static const double above = 30, below = 40;

  /// Less time difference than this between two weeks is no difference.
  static const int minutes = 5;

  /// Resting heart rate is compared only when both weeks have this many readings.
  static const int restingReadings = 3;
}

/// A plan week looked back on: what was done, what went well, what got better, what did not work, and what comes.
class WeekReport {
  const WeekReport({
    required this.index,
    required this.total,
    required this.start,
    required this.done,
    required this.planned,
    required this.seconds,
    required this.onTargetPct,
    required this.xp,
    required this.good,
    required this.gains,
    required this.wrong,
    required this.upcoming,
    required this.changes,
    required this.next,
    required this.adjusts,
  });
  final int index, total;
  final DateTime start;
  final int done, planned;

  /// All cardio of the week, also outside the plan.
  final int seconds;
  final int? onTargetPct;
  final int xp;
  final List<String> good, gains, wrong, upcoming;

  /// Why next week is as it is: the re-plan's own reasons, or what this week will lead to.
  final List<String> changes;

  /// Next week's sessions.
  final List<ScheduledSession> next;

  /// Next week has not begun: it is fitted on Monday.
  final bool adjusts;

  bool get isLast => index == total;
}

/// A week has its report once nothing in it can be done any more (all done, skipped, or Sunday has passed) and something was done.
bool weekHasReport(Iterable<ScheduledSession> week, DateTime today) => week.any((s) => s.done) && week.every((s) => !s.openOn(today));

/// The week whose report belongs on the Cardio tab: this one as soon as it is through, else the last one until the first session of the new week.
int? reportWeek(CardioPlan plan, List<ScheduledSession> all, DateTime today) {
  final now = currentWeekIndex(plan, today);
  Iterable<ScheduledSession> of(int w) => all.where((s) => s.session.week == w);
  if (weekHasReport(of(now), today)) return now;
  return now > 1 && !of(now).any((s) => s.done) && weekHasReport(of(now - 1), today) ? now - 1 : null;
}

/// The report of week [index]. [sessions] are all recorded ones, in and out of the plan. [changes] are the reasons stored with the re-plan of the
/// week after, when it has begun; before that [history] says what will decide it.
WeekReport buildWeekReport({
  required CardioPlan plan,
  required int index,
  required List<ScheduledSession> scheduled,
  required DateTime today,
  required List<WeekSession> sessions,
  List<FinishedCardio> history = const [],
  List<String> changes = const [],
  List<DatedValue> vo2 = const [],
  List<DatedValue> restingHr = const [],
}) {
  final start = dateOnly(plan.weekStart(index)), end = addDays(start, 7);
  final week = [for (final s in scheduled) if (s.session.week == index) s];
  final next = [for (final s in scheduled) if (s.session.week == index + 1) s];

  /// A plan session counts for its plan week, any other one for the week it was done in.
  bool belongs(WeekSession s, int w) => s.week != null ? s.week == w : !s.start.isBefore(addDays(start, 7 * (w - index))) && s.start.isBefore(addDays(end, 7 * (w - index)));
  final mine = [for (final s in sessions) if (belongs(s, index)) s];
  final extras = [for (final s in mine) if (s.week == null && s.seconds >= 600) s];
  final seconds = mine.fold(0, (a, s) => a + s.seconds), before = [for (final s in sessions) if (belongs(s, index - 1)) s].fold(0, (a, s) => a + s.seconds);
  final done = week.where((s) => s.done).length;

  final good = <String>[], gains = <String>[], wrong = <String>[];

  // ---- went well ----
  if (done == week.length) good.add(done == 1 ? 'You did the session of the week.' : 'You did all $done sessions.');
  final measured = [for (final s in mine) if (s.week != null && s.onTargetPct != null) s];
  final time = measured.fold(0, (a, s) => a + s.seconds);
  final target = time == 0 ? null : measured.fold(0.0, (a, s) => a + s.onTargetPct! * s.seconds) / time;
  if (target != null && target >= ReportConfig.onTarget) good.add('Your heart rate was on target ${target.round()}% of the time.');
  final ratings = [for (final s in mine) if (s.week != null) ?s.rating];
  if (ratings.isNotEmpty && ratings.length == mine.where((s) => s.week != null).length && ratings.every((r) => r == SessionRating.easy || r == SessionRating.justRight)) good.add('No session felt too hard.');
  for (final s in week.where((s) => s.done && s.doneOn != null && s.doneOn!.isAfter(s.date)).take(1)) {
    good.add('You missed ${dayName(s.date)} and made up for it on ${dayName(s.doneOn!)}.');
  }
  if (extras.isNotEmpty) good.add('You did ${extras.length == 1 ? 'an extra session' : '${extras.length} extra sessions'} outside the plan, ${formatMinutes(extras.fold(0, (a, s) => a + s.seconds) ~/ 60)}.');
  if (good.isEmpty) good.add('You did $done of ${week.length} sessions.');

  // ---- gains ----
  final earlier = [for (final s in sessions) if (s.start.isBefore(start) && !belongs(s, index)) s];
  int longest(Iterable<WeekSession> l) => l.fold(0, (a, s) => math.max(a, s.seconds)) ~/ 60;
  if (longest(earlier) > 0 && longest(mine) > longest(earlier)) gains.add('Your longest session so far: ${longest(mine)} min.');
  final run = _longestRun(mine), runBefore = _longestRun(earlier);
  if (runBefore > 0 && run > runBefore) gains.add('You ran ${_span(run)} without a walk, up from ${_span(runBefore)}.');
  final more = (seconds - before) ~/ 60;
  if (before > 0 && more >= ReportConfig.minutes) gains.add('${formatMinutes(more)} more cardio than the week before.');
  final v0 = [for (final v in vo2) if (v.date.isBefore(start)) v].lastOrNull?.value, v1 = [for (final v in vo2) if (!v.date.isBefore(start) && v.date.isBefore(end)) v].lastOrNull?.value;
  final dv = v0 == null || v1 == null ? 0.0 : v1 - v0;
  if (dv >= AdaptConfig.vo2RiseMin) gains.add('VO2 max up ${dv.toStringAsFixed(1)}, to ${v1!.toStringAsFixed(1)}.');
  final r0 = _mean(restingHr, addDays(start, -7), start), r1 = _mean(restingHr, start, end);
  final dr = r0 == null || r1 == null ? 0.0 : r1 - r0;
  if (dr <= -AdaptConfig.rhrFallMin) gains.add('Resting heart rate down ${(-dr).round()} bpm, to ${r1!.round()}.');

  // ---- what did not work: one line a session, the most telling one ----
  final missed = <ScheduledSession>[];
  for (final s in week) {
    final tries = [for (final x in mine) if (x.key == s.session.key) x]..sort((a, b) => b.donePct.compareTo(a.donePct));
    final x = tries.firstOrNull;
    if (x == null) {
      if (!s.done) missed.add(s);
      continue;
    }
    final day = dayName(x.start), above = x.abovePct ?? 0, below = x.onTargetPct == null ? 0.0 : 100 - x.onTargetPct! - above;
    final line = !s.done
        ? '$day’s session stopped at ${x.donePct.round()}%, too early to count as done.'
        : x.rating == SessionRating.couldntFinish
            ? 'You could not finish $day’s session.'
            : x.donePct < 80
                ? 'You did ${x.donePct.round()}% of $day’s session.'
                : above > ReportConfig.above
                    ? 'Your heart rate was above the range for ${above.round()}% of $day’s session. Go a little slower next time.'
                    : x.rating == SessionRating.hard
                        ? '$day’s session felt too hard.'
                        : (x.onTargetPct ?? 100) < ReportConfig.offTarget && below > ReportConfig.below
                            ? 'Your heart rate was below the range for ${below.round()}% of $day’s session. You can push a little more.'
                            : null;
    if (line != null) wrong.add(line);
  }
  if (missed.length > 2) {
    final days = [for (final s in missed) dayName(s.date)];
    wrong.insert(0, '${missed.length} sessions were not done: ${days.sublist(0, days.length - 1).join(', ')} and ${days.last}.');
  } else {
    wrong.insertAll(0, [for (final s in missed) '${dayName(s.date)}’s ${sessionTitle(s.session)} was not done.']);
  }
  if (dv <= -AdaptConfig.vo2FallMin) wrong.add('VO2 max down ${(-dv).toStringAsFixed(1)}, to ${v1!.toStringAsFixed(1)}.');
  if (dr >= AdaptConfig.rhrRiseMin) wrong.add('Resting heart rate up ${dr.round()} bpm, to ${r1!.round()}. Sleep and rest bring it down.');

  // ---- coming up ----
  final upcoming = <String>[], begun = !today.isBefore(end);
  if (index < plan.weeks.length) {
    final a = plan.weeks[index - 1], b = plan.weeks[index];
    final minutes = b.minutes, d = minutes - a.minutes;
    upcoming.add('${next.length == 1 ? '1 session' : '${next.length} sessions'}, ${formatMinutes(minutes)}${d.abs() < ReportConfig.minutes || b.isEasy ? '' : ': ${formatMinutes(d.abs())} ${d > 0 ? 'more' : 'less'} than week $index'}.');
    if (b.isEasy) upcoming.add('An easier week, so your body can catch up.');
    if (b.phase != a.phase) upcoming.add('A new phase begins: ${b.phase}.');
  }
  final decision = history.isEmpty ? null : decideAfterSession(history);
  return WeekReport(
    index: index,
    total: plan.weeks.length,
    start: start,
    done: done,
    planned: week.length,
    seconds: seconds,
    onTargetPct: target?.round(),
    xp: mine.fold(0, (a, s) => a + s.xp),
    good: good,
    gains: gains,
    wrong: wrong,
    upcoming: upcoming,
    changes: index == plan.weeks.length
        ? const []
        : begun
            ? [for (final c in changes) _lookingBack(c)]
            : [if (decision != null && (decision.action != AdaptAction.keep || decision.messageKey == 'easy_once')) _lookingBack(decision.reason)],
    next: next,
    adjusts: index < plan.weeks.length && !begun,
  );
}

/// The longest stretch of running in one go that was asked for and done, in seconds.
int _longestRun(Iterable<WeekSession> l) {
  var best = 0;
  for (final s in l) {
    final p = s.planned;
    if (p == null || !p.modality.isRunning || s.donePct < 90) continue;
    for (final x in p.steps) {
      if (x.label == 'run' || (x.kind == StepKind.steady && x.zone >= 2)) best = math.max(best, x.seconds);
    }
  }
  return best;
}

/// The plan's reasons are worded for the moment after a session; in a report "it" needs a name.
String _lookingBack(String reason) => reason
    .replaceFirst('You rated it hard, so you repeat this session', 'You rated your last session hard, so you repeat it')
    .replaceFirst('above the target most of the time, so you repeat this session', 'above the target for most of your last session, so you repeat it');

String _span(int seconds) => seconds < 60 ? '$seconds s' : seconds % 60 == 0 ? '${seconds ~/ 60} min' : '${(seconds / 60).toStringAsFixed(1)} min';

double? _mean(List<DatedValue> l, DateTime from, DateTime to) {
  final v = [for (final x in l) if (!x.date.isBefore(from) && x.date.isBefore(to)) x.value];
  return v.length < ReportConfig.restingReadings ? null : v.reduce((a, b) => a + b) / v.length;
}
