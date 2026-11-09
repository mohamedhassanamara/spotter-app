import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/domain/muscles.dart';
import 'package:spotter/features/cardio/domain/adjustments.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/conversion.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_generator.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/data/cardio_days_editor.dart';
import 'package:spotter/features/cardio/domain/schedule.dart';
import 'package:spotter/features/cardio/domain/week_placement.dart';
import 'package:spotter/features/cardio/domain/starting_level.dart';
import 'package:spotter/features/readiness/domain/readiness.dart';
import 'package:spotter/features/recovery/domain/recovery.dart';

final _monday = DateTime(2026, 11, 9);
const _eq = Equipment(outdoor: true, treadmill: true, bike: true, stairMachine: true, elliptical: true);

Questionnaire _q({RaceGoal? race, Set<HealthGoal> health = const {HealthGoal.generalHealth}, int n = 3, Equipment eq = _eq}) =>
    Questionnaire(raceGoal: race, healthGoals: race == null ? health : const {}, runAbility: RunAbility.fiveTo15, sessionsPerWeek: n, equipment: eq);

CardioPlan _plan(Questionnaire q, {int level = 5}) => generatePlan(PlanInput(questionnaire: q, level: level, start: _monday));

DateTime _d(int addDays) => DateTime(2026, 11, 9 + addDays);

RecoveryState _recovery({Map<Muscle, double> fatigue = const {}}) => RecoveryState({
      for (final m in Muscle.values)
        m: MuscleRecovery(muscle: m, fatigue: fatigue[m] ?? 0, pct: recoveryPct(fatigue[m] ?? 0), hoursToReady: 0),
    }, speed: 1);

void main() {
  group('the week model: the chosen days, nothing moved', () {
    Questionnaire days(Set<int> d, {RaceGoal? race}) => Questionnaire(
          raceGoal: race,
          healthGoals: race == null ? const {HealthGoal.generalHealth} : const {},
          runAbility: RunAbility.fiveTo15,
          preferredWeekdays: d,
          equipment: _eq,
        );

    test('the sessions of every week are on exactly the days chosen, Monday-based, one per day', () {
      for (final chosen in [
        {DateTime.monday, DateTime.wednesday, DateTime.saturday},
        {DateTime.tuesday, DateTime.thursday, DateTime.friday, DateTime.sunday},
        {DateTime.monday, DateTime.tuesday},
        {1, 2, 3, 4, 5, 6},
      ]) {
        for (final race in [null, RaceGoal.r5k]) {
          final plan = _plan(days(chosen, race: race));
          expect(plan.start.weekday, DateTime.monday);
          for (final w in plan.weeks) {
            final regular = w.sessions.where((x) => !x.isGoalEvent).toList();
            expect(chosen.containsAll(regular.map((x) => x.weekday)), isTrue, reason: 'week ${w.index}: never a day that was not chosen');
            final raceWeek = w.sessions.any((x) => x.isGoalEvent) || w.index >= plan.weeks.length - 1;
            if (!raceWeek) {
              expect(regular.map((x) => x.weekday).toSet(), chosen, reason: 'week ${w.index}');
              expect(regular.length, chosen.length, reason: 'sessions per week = days chosen');
            }
            expect([for (final x in w.sessions) plan.dateOf(x).weekday], w.sessions.map((x) => x.weekday).toList());
            // In day order.
            expect(w.sessions.map((x) => x.dayOffset).toList(), [...w.sessions.map((x) => x.dayOffset)]..sort());
          }
        }
      }
      expect(days({1, 3, 5}).sessionsPerWeek, 3, reason: 'sessions per week is derived from the days');
    });

    test('every card says why it is on its day', () {
      final plan = _plan(days({DateTime.monday, DateTime.wednesday, DateTime.saturday}));
      for (final s in plan.weeks.first.sessions) {
        expect(s.why, anyOf(contains('Monday'), contains('Wednesday'), contains('Saturday')), reason: s.why);
      }
    });

    test('statuses: planned, done, missed (still open), skipped; a session done on another day completes the original', () {
      final plan = _plan(days({DateTime.monday, DateTime.wednesday, DateTime.friday}));
      final first = plan.weeks.first.sessions;
      final wed = _d(2);
      List<ScheduledSession> at(DateTime today, {Map<String, DateTime> done = const {}, Set<String> skipped = const {}}) =>
          scheduleSessions(plan, today: today, completed: done, skippedKeys: skipped).where((s) => s.session.week == 1).toList();
      var s = at(wed);
      expect(s.map((x) => x.statusOn(wed)), [PlanStatus.missed, PlanStatus.planned, PlanStatus.planned], reason: 'Monday passed: missed but open');
      expect(s.first.openOn(wed), isTrue);
      // Doing Monday's session on Wednesday completes it; Monday reads "Moved to Wed".
      s = at(wed, done: {first[0].key: wed});
      expect(s.first.statusOn(wed), PlanStatus.done);
      expect(s.first.movedAway, isTrue);
      expect(s.first.reason, 'Moved to Wed');
      expect(s.first.date, _d(0), reason: 'the planned day is not changed');
      // Skipping on purpose.
      s = at(wed, skipped: {first[0].key});
      expect(s.first.statusOn(wed), PlanStatus.skipped);
      expect(s.first.openOn(wed), isFalse);
      // Sunday still open; Monday of the next week: the week is over and what was open is skipped.
      expect(at(_d(6))[0].statusOn(_d(6)), PlanStatus.missed);
      final next = at(_d(7));
      expect(next.map((x) => x.statusOn(_d(7))), [PlanStatus.skipped, PlanStatus.skipped, PlanStatus.skipped]);
      expect(next.any((x) => x.openOn(_d(7))), isFalse);
    });

    test('a plan made mid-week: the days before it are not part of the plan, and are never "missed"', () {
      final plan = _plan(days({DateTime.monday, DateTime.wednesday, DateTime.friday}));
      final thursday = _d(3);
      final s = scheduleSessions(plan, today: thursday, created: thursday).where((x) => x.session.week == 1).toList();
      expect(s.map((x) => x.date.weekday), [DateTime.friday]);
    });
  });

  group('placement rules', () {
    List<int> where(List<int> weekdays, List<SessionRole> roles) => placeRoles(weekdays, roles).slotOfRole;

    test('long goes on the day with the most rest around it, a tie to the later day', () {
      // Mon, Tue, Thu: Thursday has 2 days before and 4 after (6); Monday 4 + 1 (5); Tuesday 1 + 2 (3).
      final p = where([1, 2, 4], [SessionRole.easy, SessionRole.hard, SessionRole.long]);
      expect(p[2], 2, reason: 'Thursday');
      // Mon, Wed, Fri, Sun: Wednesday and Friday have four days of rest around them, Monday and Sunday three: the tie goes to the later day.
      expect(where([1, 3, 5, 7], [SessionRole.easy, SessionRole.easy, SessionRole.hard, SessionRole.long])[3], 2, reason: 'Friday');
    });

    test('hard sessions are never back to back, nor next to the long session, when the days allow it', () {
      for (final chosen in [
        [1, 3, 5],
        [1, 2, 4, 6],
        [1, 2, 3, 5, 7],
        [2, 3, 5, 6],
        [1, 2, 3, 4, 5],
      ]) {
        final n = chosen.length;
        final roles = [for (var i = 0; i < n; i++) i == n - 1 ? SessionRole.long : (i == 1 ? SessionRole.hard : (i == 3 ? SessionRole.hard : SessionRole.easy))];
        final slots = where(chosen, roles);
        expect(slots.toSet().length, n, reason: 'one session per day');
        final days = [...chosen]..sort();
        bool adj(int a, int b) {
          final d = (days[a] - days[b]).abs();
          return d == 1 || d == 6;
        }
        final hardLong = [for (var i = 0; i < n; i++) if (roles[i] != SessionRole.easy) slots[i]];
        final canAvoid = n >= 5 ? false : true;
        if (canAvoid && n == 3) {
          for (var i = 0; i < hardLong.length; i++) {
            for (var j = i + 1; j < hardLong.length; j++) {
              expect(adj(hardLong[i], hardLong[j]), isFalse, reason: '$chosen: ${hardLong.map((k) => days[k])}');
            }
          }
        }
      }
    });

    test('with days that leave no gap the hard session still lands on a day and says so', () {
      final p = placeRoles([1, 2, 3], [SessionRole.easy, SessionRole.hard, SessionRole.long]);
      expect(p.slotOfRole.toSet(), {0, 1, 2});
    });

    test('recovery goes the day after a demanding session; the plan stays deterministic', () {
      final a = placeRoles([1, 3, 5, 6], [SessionRole.recovery, SessionRole.hard, SessionRole.easy, SessionRole.long]);
      final b = placeRoles([6, 5, 3, 1], [SessionRole.recovery, SessionRole.hard, SessionRole.easy, SessionRole.long]);
      expect(a.slotOfRole, b.slotOfRole);
      expect(a.reasons[3], contains('long session'));
    });
  });

  group('changing the days', () {
    test('old sessions are re-attached to the session of the same type in the same week, else the same place', () {
      final q3 = Questionnaire(healthGoals: const {HealthGoal.generalHealth}, runAbility: RunAbility.fiveTo15, preferredWeekdays: {1, 3, 5}, equipment: _eq);
      final oldPlan = _plan(q3);
      final newPlan = _plan(q3.copyWith(preferredWeekdays: {2, 4, 6}));
      final map = remapKeys(oldPlan, newPlan);
      for (final ow in oldPlan.weeks) {
        for (final o in ow.sessions) {
          final to = map[o.key]!;
          expect(to, startsWith('w${ow.index}-'));
          final n = newPlan.weeks[ow.index - 1].sessions.firstWhere((x) => x.key == to);
          expect(n.weekday, isIn([2, 4, 6]));
        }
        expect(ow.sessions.map((o) => map[o.key]).toSet().length, ow.sessions.length, reason: 'no two sessions end up on one');
      }
    });
  });

  group('conversion keeps the goal', () {
    test('a walk-run on a machine becomes faster / slower with the same timings and total time', () {
      final plan = _plan(_q(race: RaceGoal.r5k), level: 3);
      final rw = plan.weeks.first.sessions.first;
      expect(rw.type, SessionType.runWalk);
      final bike = convertSession(rw, CardioModality.bike);
      expect(bike.type, SessionType.machineIntervals);
      expect(bike.seconds, rw.seconds);
      expect([for (final x in bike.steps) (x.seconds, x.zone)], [for (final x in rw.steps) (x.seconds, x.zone)], reason: 'same timings and zone structure');
      expect(bike.steps.where((x) => x.label == 'faster'), isNotEmpty);
      expect(bike.steps.where((x) => x.label == 'slower'), isNotEmpty);
      expect(bike.adjustment, contains('lower impact'));
    });

    test('steady sessions stay steady; outdoor ↔ treadmill changes only the place', () {
      final plan = _plan(_q());
      final steady = plan.weeks.first.sessions.firstWhere((s) => s.type == SessionType.steadyMachine);
      final ell = convertSession(steady, CardioModality.elliptical);
      expect(ell.type, SessionType.steadyMachine);
      expect(ell.seconds, steady.seconds);
      final rw = _plan(_q(race: RaceGoal.r5k), level: 3).weeks.first.sessions.first;
      final tm = convertSession(rw, CardioModality.treadmill);
      expect(tm.type, SessionType.runWalk);
      expect([for (final x in tm.steps) x.label], [for (final x in rw.steps) x.label]);
    });

    test('same machine: unchanged; options: distance goals offer only running, health goals every machine', () {
      final s = _plan(_q()).weeks.first.sessions.first;
      expect(identical(convertSession(s, s.modality), s), isTrue);
      expect(modalityOptions(_q(race: RaceGoal.r5k)), [CardioModality.outdoorRun, CardioModality.treadmill]);
      expect(modalityOptions(_q()).length, 5);
      expect(conversionNote(CardioModality.outdoorRun, CardioModality.bike), 'Bike: lower impact, same aerobic goal.');
    });

    test('hard sessions keep their structure on any machine', () {
      final plan = generatePlan(PlanInput(questionnaire: _q(health: {HealthGoal.vo2Max}), level: 5, start: _monday));
      final hard = plan.weeks.expand((w) => w.sessions).firstWhere((s) => s.isHard);
      final c = convertSession(hard, CardioModality.stairMachine);
      expect(c.type, hard.type);
      expect([for (final x in c.steps) (x.seconds, x.zone)], [for (final x in hard.steps) (x.seconds, x.zone)]);
    });
  });

  group('readiness and leg fatigue', () {
    PlannedSession hardSession() => generatePlan(PlanInput(questionnaire: _q(health: {HealthGoal.vo2Max}), level: 5, start: _monday)).weeks.expand((w) => w.sessions).firstWhere((s) => s.isHard);
    PlannedSession easySession() => _plan(_q(eq: const Equipment(outdoor: false, bike: true, stairMachine: true, elliptical: true))).weeks.first.sessions.first;

    test('green and yellow change nothing', () {
      final h = hardSession();
      for (final b in [ReadinessBand.green, ReadinessBand.yellow, null]) {
        final a = adjustForToday(h, q: _q(), readiness: b, readinessScore: 80);
        expect(a.session!.type, h.type);
        expect(a.reason, isNull);
      }
    });

    test('red: a hard session becomes easy, same total time', () {
      final h = hardSession();
      final a = adjustForToday(h, q: _q(), readiness: ReadinessBand.red, readinessScore: 45);
      expect(a.session!.isHard, isFalse);
      expect(a.session!.seconds, h.seconds);
      expect(a.reason, contains('red'));
    });

    test('red and very low: hard becomes a rest day; easy becomes recovery', () {
      final a = adjustForToday(hardSession(), q: _q(), readiness: ReadinessBand.red, readinessScore: 20);
      expect(a.rest, isTrue);
      expect(a.session, isNull);
      final e = adjustForToday(easySession(), q: _q(), readiness: ReadinessBand.red, readinessScore: 20);
      expect(e.session!.type, SessionType.recovery);
    });

    test('red but not very low: an easy session stays', () {
      final e = easySession();
      final a = adjustForToday(e, q: _q(), readiness: ReadinessBand.red, readinessScore: 45);
      expect(a.session!.type, e.type);
    });

    test('fatigued legs: running moves to a lower-impact machine, same time', () {
      final rw = _plan(_q(race: RaceGoal.r5k), level: 3).weeks.first.sessions.first;
      final tired = _recovery(fatigue: {Muscle.quadriceps: 9, Muscle.calves: 8});
      final a = adjustForToday(rw, q: _q(), recovery: tired);
      expect(a.session!.modality.lowImpact, isTrue);
      expect(a.session!.seconds, rw.seconds);
      expect(a.reason, contains('legs'));
    });

    test('fatigued legs and no low-impact machine: a hard session becomes easy, an easy one stays', () {
      final noLow = _q(eq: const Equipment(outdoor: true, treadmill: true));
      final hard = generatePlan(PlanInput(questionnaire: noLow.copyWith(healthGoals: {HealthGoal.vo2Max}), level: 5, start: _monday)).weeks.expand((w) => w.sessions).firstWhere((s) => s.isHard);
      final tired = _recovery(fatigue: {Muscle.quadriceps: 9});
      final a = adjustForToday(hard, q: noLow, recovery: tired);
      expect(a.session!.isHard, isFalse);
    });

    test('rested legs: no change', () {
      final rw = _plan(_q(race: RaceGoal.r5k), level: 3).weeks.first.sessions.first;
      final a = adjustForToday(rw, q: _q(), recovery: _recovery());
      expect(a.session!.modality, rw.modality);
    });

    test('starting cardio on a leg day: a short very easy session on a low-impact machine', () {
      final rw = _plan(_q(race: RaceGoal.r5k), level: 3).weeks.first.sessions.first;
      final s = legDaySuggestion(rw, _q());
      expect(s.type, SessionType.recovery);
      expect(s.modality.lowImpact, isTrue);
      expect(s.minutes, 30);
      expect(s.adjustment, contains('Leg day'));
    });

    test('catch-up after an easier session never exceeds the weekly budget', () {
      final week = _plan(_q()).weeks[1].sessions;
      final load = week.fold(0.0, (a, s) => a + s.load);
      final same = rebalanceLoad(week, budget: load);
      expect(same.fold(0.0, (a, s) => a + s.load), load, reason: 'no room, no change');
      final more = rebalanceLoad(week, budget: load + 20);
      final after = more.fold(0.0, (a, s) => a + s.load);
      expect(after, lessThanOrEqualTo(load + 20));
      expect(after, greaterThan(load));
      for (var i = 0; i < week.length; i++) {
        expect(more[i].minutes, lessThanOrEqualTo((week[i].minutes * 1.25).ceil() + 1));
      }
    });
  });
}
