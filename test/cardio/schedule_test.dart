import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/domain/muscles.dart';
import 'package:spotter/features/cardio/domain/adjustments.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/conversion.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_generator.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/domain/schedule.dart';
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
  group('scheduler', () {
    test('without rules every session is on its plan day', () {
      final plan = _plan(_q());
      final s = scheduleSessions(plan, today: _monday);
      expect(s.every((x) => !x.moved), isTrue);
      expect(s.length, plan.weeks.fold<int>(0, (a, w) => a + w.sessions.length));
    });

    test('a leg day is a cardio rest day: sessions move to the next free non-leg day', () {
      final plan = _plan(_q());
      final nominal = plan.weeks.first.sessions.map((s) => plan.dateOf(s)).toList();
      final leg = nominal[1]; // Wednesday
      final s = scheduleSessions(plan, today: _monday, rules: SchedulingRules(legDays: {leg}, legDayNames: {leg: 'Lower'}));
      expect(s.where((x) => x.date == leg), isEmpty);
      final moved = s.firstWhere((x) => x.nominal == leg);
      expect(moved.moved, isTrue);
      expect(moved.reason, contains('Lower'));
      // Never two sessions on one day.
      final dates = [for (final x in s.where((x) => x.session.week == 1)) x.date];
      expect(dates.toSet().length, dates.length);
    });

    test('rebalancing after an unexpected leg day keeps the week\'s sessions and spreads them', () {
      final plan = _plan(_q(n: 4));
      final wk1 = plan.weeks.first.sessions.length;
      final today = _d(2);
      final s = scheduleSessions(plan, today: today, rules: SchedulingRules(legDays: {today}));
      final week1 = s.where((x) => x.session.week == 1).toList();
      expect(week1.length, wk1);
      expect(week1.where((x) => x.date == today), isEmpty);
      expect(week1.every((x) => x.date.isAfter(today) || x.date.isBefore(today)), isTrue);
    });

    test('past sessions that are not done are not dragged forward; done ones keep their day', () {
      final plan = _plan(_q());
      final first = plan.weeks.first.sessions.first;
      final s = scheduleSessions(plan, today: _d(3), completed: {first.key: _d(0)});
      final done = s.firstWhere((x) => x.session.key == first.key);
      expect(done.done, isTrue);
      expect(done.date, _d(0));
      final week1Pending = s.where((x) => x.session.week == 1 && !x.done);
      expect(week1Pending.every((x) => !x.date.isBefore(_d(3))), isTrue, reason: 'missed sessions reschedule within the week, from today');
    });

    test('never two hard days in a row, even when moved', () {
      final q = _q(race: RaceGoal.r10k, n: 4);
      final plan = generatePlan(PlanInput(questionnaire: q.copyWith(runAbility: RunAbility.thirtyPlus), level: 9, start: _monday));
      for (final legWd in [1, 2, 3, 4, 5, 6, 7]) {
        final legs = {
          for (var i = 0; i < 12 * 7; i++)
            if (_d(i).weekday == legWd) _d(i),
        };
        final s = scheduleSessions(plan, today: _monday, rules: SchedulingRules(legDays: legs));
        expect(s.where((x) => legs.contains(x.date)), isEmpty);
        final hard = [for (final x in s) if (x.session.isHard) x.date]..sort();
        for (var i = 1; i < hard.length; i++) {
          expect(hard[i].difference(hard[i - 1]).inDays, greaterThan(1), reason: 'leg weekday $legWd');
        }
        final all = [for (final x in s) x.date];
        expect(all.toSet().length, all.length, reason: 'one session a day');
      }
    });

    test('sprints are never the day before a leg day', () {
      final q = _q(health: {HealthGoal.explosiveness}, n: 4);
      final plan = generatePlan(PlanInput(questionnaire: q, level: 6, start: _monday, baseReady: true));
      final legs = {for (var i = 0; i < 84; i++) if (_d(i).weekday == DateTime.thursday) _d(i)};
      final before = {for (final l in legs) l.subtract(const Duration(days: 1))};
      final s = scheduleSessions(plan, today: _monday, rules: SchedulingRules(legDays: legs, noHardDays: before));
      for (final x in s.where((x) => x.session.isSprint)) {
        expect(before.contains(x.date), isFalse);
        expect(legs.contains(x.date), isFalse);
      }
    });

    test('a hard session with no safe day becomes an easy one', () {
      final q = _q(health: {HealthGoal.vo2Max}, n: 2);
      final plan = generatePlan(PlanInput(questionnaire: q, level: 6, start: _monday));
      // Only Mondays and Tuesdays are free: the hard session and the long one end up adjacent...
      final legs = {for (var i = 0; i < 100; i++) if (![1, 2].contains(_d(i).weekday)) _d(i)};
      final s = scheduleSessions(plan, today: _monday, rules: SchedulingRules(legDays: legs));
      final hardDays = [for (final x in s) if (x.session.isHard) x.date]..sort();
      for (var i = 1; i < hardDays.length; i++) {
        expect(hardDays[i].difference(hardDays[i - 1]).inDays, greaterThan(1));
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
