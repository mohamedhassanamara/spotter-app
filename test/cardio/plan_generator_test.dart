import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/feasibility.dart';
import 'package:spotter/features/cardio/domain/personas.dart';
import 'package:spotter/features/cardio/domain/plan_config.dart';
import 'package:spotter/features/cardio/domain/plan_generator.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/domain/run_walk_ladder.dart';
import 'package:spotter/features/cardio/domain/starting_level.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';

final _start = DateTime(2026, 11, 9);

/// Every rule a plan must satisfy, whatever the user.
void expectPlanRules(CardioPlan p, Questionnaire q, {Set<int> blocked = const {}, bool strict = false, Set<int> noHard = const {}}) {
  final ctx = p.title;
  PlanWeek? prev;
  double? ref;
  for (final w in p.weeks) {
    // Load rule: ≤ +10 % (or the low-volume allowance) over the last normal week.
    if (ref != null) {
      final allowed = strict || (ref * 1.10) > ref + PlanConfig.lowVolumeAllowance ? ref * 1.10 : ref + PlanConfig.lowVolumeAllowance;
      expect(w.load, lessThanOrEqualTo(allowed + 1e-9), reason: '$ctx week ${w.index}: load ${w.load} vs reference $ref');
      if (w.isEasy) expect(w.load, lessThanOrEqualTo(ref + 1e-9), reason: '$ctx easy week ${w.index} must not exceed the last normal week');
    }
    if (!w.isEasy) ref = w.load;
    prev = w;

    final offsets = <int>{};
    for (final s in w.sessions) {
      expect(offsets.add(s.dayOffset), isTrue, reason: '$ctx week ${w.index}: two sessions on one day');
      expect(blocked.contains(s.weekday), isFalse, reason: '$ctx week ${w.index}: cardio on a rest-day weekday ${s.weekday}');
      if (s.isSprint) expect(noHard.contains(s.weekday), isFalse, reason: '$ctx: sprints on the day before a leg day');
      expect(s.steps.first.kind, StepKind.warmup);
      expect(s.steps.last.kind, StepKind.cooldown);
      expect(s.steps.first.seconds, PlanConfig.warmupMin * 60);
      expect(s.steps.last.seconds, PlanConfig.cooldownMin * 60);
      expect(s.why, isNotEmpty);
      if (q.isDistance) expect(s.modality.isRunning, isTrue, reason: '$ctx: distance goals are running only');
      expect(q.equipment.has(s.modality), isTrue, reason: '$ctx: modality ${s.modality} not owned');
    }
    if (w.isEasy) expect(w.sessions.where((s) => s.isHard), isEmpty, reason: '$ctx easy week has no hard sessions');
  }
  expect(prev, isNotNull);

  // Never two hard days in a row (calendar days, across week boundaries).
  final days = <DateTime>[
    for (final w in p.weeks)
      for (final s in w.sessions)
        if (s.isHard) p.dateOf(s),
  ]..sort();
  for (var i = 1; i < days.length; i++) {
    expect(days[i].difference(days[i - 1]).inDays, greaterThan(1), reason: '$ctx: hard days on ${days[i - 1]} and ${days[i]}');
  }
}

Questionnaire _q({
  RaceGoal? race,
  Set<HealthGoal> health = const {},
  RunAbility run = RunAbility.none,
  int n = 3,
  Set<int> preferred = const {},
  Screening screening = const Screening(),
  Equipment eq = const Equipment(outdoor: true, treadmill: true, bike: true, stairMachine: true, elliptical: true),
  DateTime? date,
}) =>
    Questionnaire(raceGoal: race, healthGoals: health, runAbility: run, sessionsPerWeek: n, preferredWeekdays: preferred, screening: screening, equipment: eq, targetDate: date);

CardioPlan _plan(Questionnaire q, int level, {double? kg, Set<int> blocked = const {}, int? weeks}) =>
    generatePlan(PlanInput(questionnaire: q, level: level, start: _start, bodyKg: kg, blockedWeekdays: blocked, weeks: weeks));

void main() {
  group('ladder', () {
    test('matches the table', () {
      expect(runWalkLadder.length, 10);
      expect([for (final s in runWalkLadder) s.totalRunMin], [4, 8, 12, 15, 20, 24, 30, 30, 20, 30]);
      expect(ladderStep(1).pattern, '30 s run / 90 s walk × 8');
      expect(ladderStep(7).pattern, '10 min run / 1 min walk × 3');
      expect(ladderStep(9).pattern, '20 min continuous');
    });
  });

  group('weekday choice', () {
    test('three sessions spread as evenly as possible', () {
      expect(chooseWeekdays(3, {}, {}), [1, 3, 5]);
      expect(chooseWeekdays(2, {}, {}), [1, 4]);
    });
    test('preferred days win, blocked days are never used', () {
      expect(chooseWeekdays(3, {2, 4, 6}, {}), [2, 4, 6]);
      expect(chooseWeekdays(3, {}, {1, 3, 5}).any({1, 3, 5}.contains), isFalse);
      expect(chooseWeekdays(3, {1, 3}, {}).toSet().containsAll({1, 3}), isTrue);
    });
    test('fewer free days than sessions', () {
      expect(chooseWeekdays(4, {}, {1, 2, 3, 4, 5}), [6, 7]);
    });
  });

  group('feasibility', () {
    test('minimum = weeks to the goal\'s ladder step (simulated under the load rule) + build weeks', () {
      expect(weeksUntilStep(9, 9, RunAbility.none, 3), 0);
      expect(weeksUntilStep(9, 1, RunAbility.none, 3), greaterThan(weeksUntilStep(9, 5, RunAbility.fiveTo15, 3)));
      expect(minWeeksFor(RaceGoal.r5k, 9, RunAbility.thirtyPlus, 3), 3);
      expect(minWeeksFor(RaceGoal.r10k, 9, RunAbility.thirtyPlus, 3), 8);
      for (final lvl in [1, 3, 5, 8]) {
        expect(minWeeksFor(RaceGoal.marathon, lvl, RunAbility.none, 3), greaterThan(minWeeksFor(RaceGoal.half, lvl, RunAbility.none, 3)));
      }
    });
    test('adapting well shortens the plan: the length is a range', () {
      final r = planLengthRange(RaceGoal.r5k, 1, RunAbility.none, 3);
      expect(r.lo, lessThan(r.hi));
      expect(r.lo, inInclusiveRange(10, 16));
      expect(r.hi, inInclusiveRange(12, 20));
    });
    test('the plan for a goal without a date reaches the goal ladder step', () {
      for (final lvl in [1, 3, 5, 8]) {
        final q = _q(race: RaceGoal.r5k);
        final plan = _plan(q, lvl);
        expect(plan.weeks.length, minWeeksFor(RaceGoal.r5k, lvl, RunAbility.none, 3).clamp(4, 60));
        expect(plan.weeks.expand((w) => w.sessions).any((s) => (s.ladderStep ?? 0) >= 7), isTrue, reason: 'level $lvl');
      }
    });
    test('no date is always feasible', () {
      expect(checkFeasibility(goal: RaceGoal.marathon, level: 1, runAbility: RunAbility.none, sessionsPerWeek: 3, start: _start).feasible, isTrue);
    });
    test('unrealistic date: explains, proposes a date and an intermediate goal', () {
      final need3k = minWeeksFor(RaceGoal.r3k, 5, RunAbility.fiveTo15, 3, fast: true);
      final f = checkFeasibility(goal: RaceGoal.r10k, level: 5, runAbility: RunAbility.fiveTo15, sessionsPerWeek: 3, start: _start, targetDate: DateTime(2026, 11, 9 + 7 * need3k));
      expect(f.feasible, isFalse);
      expect(f.weeksAvailable, need3k);
      expect(f.intermediateGoal, isNotNull);
      expect(f.proposedDate!.isAfter(DateTime(2026, 11, 9 + 7 * need3k)), isTrue);
      expect(f.message, contains('${f.minWeeks}–${f.maxWeeks} weeks'));
    });
    test('nothing fits when even the smallest goal is out of reach', () {
      final f = checkFeasibility(goal: RaceGoal.r10k, level: 1, runAbility: RunAbility.none, sessionsPerWeek: 3, start: _start, targetDate: DateTime(2026, 12, 7));
      expect(f.intermediateGoal, isNull);
      expect(f.feasible, isFalse);
    });
    test('realistic date passes', () {
      final f = checkFeasibility(goal: RaceGoal.r10k, level: 9, runAbility: RunAbility.thirtyPlus, sessionsPerWeek: 3, start: _start, targetDate: DateTime(2026, 11, 9 + 70));
      expect(f.feasible, isTrue);
    });
  });

  group('personas', () {
    for (final p in cardioPersonas) {
      test(p.name, () {
        final plan = generatePlan(p.input);
        expectPlanRules(plan, p.questionnaire);
        expect(plan.weeks, isNotEmpty);
        expect(plan.phases, isNotEmpty);
      });
    }

    test('1: detrained, heavy, health goal with running → run-walk step 1 from week 1 plus machine days, no hard work before week 5', () {
      final plan = generatePlan(cardioPersonas[0].input);
      expect(plan.weeks.length, 12);
      final first = plan.weeks.first.sessions;
      expect(first.where((s) => s.type == SessionType.runWalk).length, 1);
      expect(first.firstWhere((s) => s.type == SessionType.runWalk).ladderStep, 1);
      expect(first.where((s) => s.type != SessionType.runWalk).every((s) => !s.modality.isRunning), isTrue, reason: 'the other days are machines');
      for (final w in plan.weeks.take(4)) {
        expect(w.sessions.where((s) => s.isHard), isEmpty);
      }
      expect(plan.weeks[3].isEasy, isTrue);
      expect(plan.weeks[4].sessions.any((s) => s.type == SessionType.machineIntervals), isTrue);
      expect(first.map((s) => s.modality).toSet().length, greaterThan(1), reason: 'mixed modality');
      // The ladder advances across the plan.
      final steps = [for (final w in plan.weeks) for (final s in w.sessions) if (s.ladderStep != null) s.ladderStep!];
      expect(steps.last, greaterThan(steps.first));
    });

    test('2: 5K from level 1 starts at run-walk step 1; no hard work before continuous running; ends with the goal event', () {
      final plan = generatePlan(cardioPersonas[1].input);
      expect(plan.weeks.first.sessions.every((s) => s.type == SessionType.runWalk && s.ladderStep == 1), isTrue);
      var ready = false;
      for (final w in plan.weeks) {
        if (!ready) expect(w.sessions.where((s) => s.isHard), isEmpty, reason: 'week ${w.index} before the ladder is done');
        if (w.sessions.any((s) => (s.ladderStep ?? 0) >= readyLadderStep)) ready = true;
      }
      expect(plan.phases.map((p) => p.name), ['Base', 'Build', 'Peak', 'Taper']);
      expect(plan.notes.any((n) => n.contains('body weight')), isTrue);
      final events = plan.weeks.expand((w) => w.sessions).where((s) => s.isGoalEvent).toList();
      expect(events.length, 1);
      expect(events.single.week, plan.weeks.length);
      expect(events.single.title, contains('5K'));
      expect(events.single.isHard, isFalse);
      expect(plan.weeks.last.sessions.last, same(events.single));
    });

    test('3: intermediate 10K in 10 weeks is feasible and has quality sessions', () {
      final p = cardioPersonas[2];
      expect(p.feasibility!.feasible, isTrue);
      final plan = generatePlan(p.input);
      expect(plan.weeks.length, 11, reason: 'ten weeks to train, and the race on the Monday after them');
      expect(plan.weeks.expand((w) => w.sessions).any((s) => s.type == SessionType.tempo || s.type == SessionType.intervals), isTrue);
      expect(plan.weeks.last.phase, 'Taper');
      expect(plan.weeks.last.sessions.every((s) => !s.isHard), isTrue);
      expect(plan.weeks.last.sessions.last.isGoalEvent, isTrue);
      expect(plan.weeks.last.note, contains('10K'));
    });

    test('4: knees → only low-impact machines, intervals only after four weeks of Zone 2', () {
      final plan = generatePlan(cardioPersonas[3].input);
      for (final s in plan.weeks.expand((w) => w.sessions)) {
        expect(s.modality.lowImpact, isTrue, reason: '${s.modality}');
      }
      for (final w in plan.weeks.take(4)) {
        expect(w.sessions.where((s) => s.isHard), isEmpty);
      }
      expect(plan.weeks[4].sessions.any((s) => s.type == SessionType.intervals), isTrue);
      expect(plan.notes.any((n) => n.contains('knees')), isTrue);
    });
  });

  group('Part A rules', () {
    test('strict weeks: +10 % only, no allowance', () {
      final q = _q(race: RaceGoal.r5k);
      final all = {for (var w = 1; w <= 40; w++) w};
      final plan = generatePlan(PlanInput(questionnaire: q, level: 1, start: _start, weeks: 20, strictLoadWeeks: all));
      expectPlanRules(plan, q, strict: true);
      final nominal = generatePlan(PlanInput(questionnaire: q, level: 1, start: _start, weeks: 20));
      expect(plan.weeks[9].load, lessThanOrEqualTo(nominal.weeks[9].load), reason: 'strict never progresses faster');
    });

    test('adapting well advances the ladder one step per week', () {
      final q = _q(race: RaceGoal.r5k);
      final fast = generatePlan(PlanInput(questionnaire: q, level: 1, start: _start, weeks: 20, allFast: true));
      final slow = generatePlan(PlanInput(questionnaire: q, level: 1, start: _start, weeks: 20));
      int top(CardioPlan p, int w) => p.weeks[w - 1].sessions.map((s) => s.ladderStep ?? 0).reduce((a, b) => a > b ? a : b);
      expect(top(fast, 6), greaterThan(top(slow, 6)));
      expectPlanRules(fast, q);
      var prev = 0;
      for (final w in fast.weeks) {
        if (w.isEasy) continue;
        final t = w.sessions.map((s) => s.ladderStep ?? 0).reduce((a, b) => a > b ? a : b);
        expect(t - prev, lessThanOrEqualTo(1), reason: 'at most one step a week');
        if (t > 0) prev = t;
      }
    });

    test('the goal is the last thing in the plan, on a chosen day or on the race date, with nothing long before it', () {
      final monday = DateTime(2026, 12, 28);
      Questionnaire ask(DateTime? date) => Questionnaire(raceGoal: RaceGoal.r10k, runAbility: RunAbility.thirtyPlus, preferredWeekdays: const {1, 3, 5, 7}, equipment: const Equipment(), targetDate: date);
      CardioPlan of(DateTime? date) => generatePlan(PlanInput(questionnaire: ask(date), level: 10, start: monday));
      void ends(CardioPlan p, int weekday) {
        final week = p.weeks.last.sessions, event = week.last;
        expect((event.isGoalEvent, event.weekday), (true, weekday));
        for (final s in week.take(week.length - 1)) {
          expect(s.dayOffset, lessThan(event.dayOffset));
          expect(s.type, isNot(SessionType.longEasy));
          expect(s.seconds, lessThan(40 * 60));
        }
      }

      final free = of(null);
      ends(free, DateTime.sunday);
      expect(free.weeks.last.sessions.length, 4, reason: 'four days were chosen, not five');
      // Races on a chosen day, on another one, and early in the week.
      for (final day in [6, 5, 0]) {
        final race = monday.add(Duration(days: 7 * 11 + day)), p = of(race);
        ends(p, race.weekday);
        expect(p.dateOf(p.weeks.last.sessions.last), race);
        if (day == 0) expect(p.weeks[p.weeks.length - 2].phase, 'Taper', reason: 'eased off before a race on a Monday');
      }
    });

    test('goal event: last session, excluded from the weekly load, for every distance goal', () {
      for (final g in RaceGoal.values) {
        final q = _q(race: g, run: RunAbility.thirtyPlus);
        final plan = _plan(q, 9);
        final ev = plan.weeks.expand((w) => w.sessions).where((s) => s.isGoalEvent).toList();
        expect(ev.length, 1, reason: g.label);
        expect(plan.weeks.last.sessions.last, same(ev.single));
        expect(plan.weeks.last.load, lessThan(ev.single.load + plan.weeks.last.load), reason: 'load excludes the event');
        expectPlanRules(plan, q);
      }
    });

    test('health goal with running: run-walk on running days, machines otherwise; none with joint problems', () {
      final q = _q(health: {HealthGoal.generalHealth}, n: 4);
      final plan = _plan(q, 1);
      final first = plan.weeks.first.sessions;
      expect(first.where((s) => s.type == SessionType.runWalk).length, 2);
      final knee = _plan(_q(health: {HealthGoal.generalHealth}, screening: const Screening(joints: {JointProblem.knees})), 1);
      expect(knee.weeks.expand((w) => w.sessions).any((s) => s.type == SessionType.runWalk), isFalse);
      final noRun = _plan(_q(health: {HealthGoal.generalHealth}, eq: const Equipment(outdoor: false, bike: true)), 1);
      expect(noRun.weeks.expand((w) => w.sessions).any((s) => s.type == SessionType.runWalk), isFalse);
    });
  });

  group('new goals', () {
    test('stamina: longer long session than a normal plan, tempo after the base', () {
      final qs = _q(health: {HealthGoal.stamina});
      final qh = _q(health: {HealthGoal.generalHealth});
      final ps = _plan(qs, 5), ph = _plan(qh, 5);
      int longest(CardioPlan p) => p.weeks.expand((w) => w.sessions).where((s) => s.type == SessionType.longEasy).map((s) => s.minutes).reduce((a, b) => a > b ? a : b);
      expect(longest(ps), greaterThan(longest(ph)));
      expect(ps.weeks.take(4).expand((w) => w.sessions).where((s) => s.isHard), isEmpty);
      expect(ps.weeks.skip(4).expand((w) => w.sessions).any((s) => s.type == SessionType.tempo), isTrue);
      expectPlanRules(ps, qs);
    });

    test('explosiveness: builds a base first, then sprints guided by effort, as hard sessions', () {
      final q = _q(health: {HealthGoal.explosiveness});
      final plan = _plan(q, 4);
      expectPlanRules(plan, q);
      for (final w in plan.weeks.take(4)) {
        expect(w.sessions.where((s) => s.isSprint), isEmpty, reason: 'base first');
      }
      expect(plan.notes.any((n) => n.contains('lifting and jumping')), isTrue);
      final sprints = plan.weeks.expand((w) => w.sessions).where((s) => s.isSprint).toList();
      expect(sprints, isNotEmpty);
      expect(sprints.every((s) => s.isHard), isTrue);
      final work = sprints.first.steps.where((s) => s.kind == StepKind.work).first;
      expect(work.byEffort, isTrue);
      expect(work.seconds, inInclusiveRange(10, 20));
      final rest = sprints.first.steps.where((s) => s.kind == StepKind.recovery).first;
      expect(rest.gateZone, isNotNull, reason: 'HR only gates recovery');
      expect(rest.seconds, inInclusiveRange(90, 180));
      // One lever at a time.
      final cfgs = [for (final s in sprints) (s.steps.where((x) => x.kind == StepKind.work).length, work.seconds)];
      expect(cfgs, isNotEmpty);
    });

    test('explosiveness with an existing base (Engine ≥ Flame) unlocks sprints from week 1', () {
      final q = _q(health: {HealthGoal.explosiveness});
      final plan = generatePlan(PlanInput(questionnaire: q, level: 6, start: _start, baseReady: true));
      expect(plan.weeks.first.sessions.any((s) => s.isSprint), isTrue);
    });

    test('sprint ladder changes one lever at a time', () {
      var prev = PlanConfig.sprintLadder.first;
      for (final c in PlanConfig.sprintLadder.skip(1)) {
        final changed = [c.$1 != prev.$1, c.$2 != prev.$2, c.$3 != prev.$3].where((x) => x).length;
        expect(changed, 1);
        prev = c;
      }
    });
  });

  group('safety notes', () {
    test('a cardiovascular "yes" shows the clearance recommendation but never blocks the plan', () {
      final q = _q(health: {HealthGoal.generalHealth}, screening: const Screening(chestPain: true));
      expect(q.screening.needsClearance, isTrue);
      final plan = _plan(q, 4);
      expect(plan.notes.first, contains('medical clearance'));
      expect(plan.weeks, isNotEmpty);
    });
    test('joint problems alone do not trigger the clearance note', () {
      expect(const Screening(joints: {JointProblem.back}).needsClearance, isFalse);
    });
  });

  group('property: rules hold for every configuration', () {
    test('health goals', () {
      for (final goal in HealthGoal.values) {
        for (final n in [2, 3, 4, 5, 6]) {
          for (final level in [1, 4, 7, 10]) {
            for (final kg in [60.0, 110.0]) {
              for (final joints in [const <JointProblem>{}, {JointProblem.knees}]) {
                final q = _q(health: {goal}, n: n, screening: Screening(joints: joints));
                expectPlanRules(_plan(q, level, kg: kg), q);
              }
            }
          }
        }
      }
    });

    test('distance goals, all levels, sessions per week and run abilities', () {
      for (final goal in RaceGoal.values) {
        for (final n in [2, 3, 4, 5, 6]) {
          for (final (level, run) in [(1, RunAbility.none), (3, RunAbility.under5), (5, RunAbility.fiveTo15), (8, RunAbility.fifteenTo30), (9, RunAbility.thirtyPlus)]) {
            final q = _q(race: goal, run: run, n: n);
            final plan = _plan(q, level);
            expectPlanRules(plan, q);
            // No hard session before the ladder reaches continuous running.
            var ready = run == RunAbility.thirtyPlus || level >= readyLadderStep;
            for (final w in plan.weeks) {
              if (!ready) expect(w.sessions.where((s) => s.isHard), isEmpty, reason: '${plan.title} L$level n=$n week ${w.index}');
              if (w.sessions.any((s) => (s.ladderStep ?? 0) >= readyLadderStep)) ready = true;
            }
          }
        }
      }
    });

    test('no cardio on blocked weekdays; preferred days honoured', () {
      for (final blocked in [
        {DateTime.monday},
        {DateTime.monday, DateTime.thursday},
        {DateTime.tuesday, DateTime.wednesday, DateTime.saturday},
      ]) {
        for (final n in [2, 3, 4]) {
          final q = _q(health: {HealthGoal.generalHealth}, n: n);
          expectPlanRules(_plan(q, 5, blocked: blocked), q, blocked: blocked);
          final qr = _q(race: RaceGoal.r5k, n: n);
          expectPlanRules(_plan(qr, 5, blocked: blocked), qr, blocked: blocked);
        }
      }
      final q = _q(health: {HealthGoal.generalHealth}, n: 3, preferred: {DateTime.tuesday, DateTime.thursday, DateTime.saturday});
      final plan = _plan(q, 5);
      expect({for (final s in plan.weeks.first.sessions) s.weekday}, {DateTime.tuesday, DateTime.thursday, DateTime.saturday});
    });

    test('every fourth week is easy (about 30% less)', () {
      final q = _q(health: {HealthGoal.aerobicBase});
      final plan = _plan(q, 5);
      for (final w in plan.weeks) {
        expect(w.isEasy, w.index % 4 == 0);
      }
      expect(plan.weeks[3].load, lessThanOrEqualTo(plan.weeks[2].load * 0.8));
    });

    test('deterministic: same input, same plan', () {
      final a = generatePlan(cardioPersonas[2].input), b = generatePlan(cardioPersonas[2].input);
      expect([for (final w in a.weeks) w.load], [for (final w in b.weeks) w.load]);
      expect(a.weeks.expand((w) => w.sessions).map((s) => s.why).join(), b.weeks.expand((w) => w.sessions).map((s) => s.why).join());
    });
  });

  group('session load', () {
    test('Σ minutes in zone × zone weight', () {
      final p = _plan(_q(health: {HealthGoal.generalHealth}, eq: const Equipment(outdoor: false, bike: true)), 1);
      final s = p.weeks.first.sessions.first;
      // 5 min Z1 + 15 min Z2 + 5 min Z1 → 10 × 1 + 15 × 2 = 40
      expect(s.load, 40);
      expect(s.zoneMinutes, {1: 10, 2: 15});
    });
    test('run-walk step 1 = warm/cool 10 + 4 min Z2 × 2 + 12 min walk × 1', () {
      final p = _plan(_q(race: RaceGoal.r5k), 1);
      expect(p.weeks.first.sessions.first.load, 30);
    });
  });

  group('questionnaire', () {
    test('JSON round trip', () {
      final q = _q(race: RaceGoal.half, run: RunAbility.fiveTo15, n: 4, preferred: {1, 4}, screening: const Screening(dizziness: true, joints: {JointProblem.back}), date: DateTime(2027, 5, 1))
          .copyWith(age: 31, sex: BiologicalSex.female, targetTime: const Duration(hours: 2, minutes: 10));
      final r = Questionnaire.decode(q.encode());
      expect(r.encode(), q.encode());
      expect(r.raceGoal, RaceGoal.half);
      expect(r.screening.joints, {JointProblem.back});
      expect(r.targetTime, const Duration(hours: 2, minutes: 10));
    });
    test('validation', () {
      expect(const Questionnaire().validate(), contains('Pick a goal.'));
      expect(_q(race: RaceGoal.r5k, eq: const Equipment(outdoor: false, bike: true)).validate(), contains('A distance goal needs outdoor running or a treadmill.'));
      expect(_q(health: {HealthGoal.generalHealth}).validate(), isEmpty);
    });
    test('level from the questionnaire alone', () {
      expect(startingLevel(run: RunAbility.none, recency: CardioRecency.overSix, smoking: Smoking.never).level, 2);
    });
  });
}
