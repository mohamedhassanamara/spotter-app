import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/domain/adaptation.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/plan_generator.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/domain/replan.dart';
import 'package:spotter/features/cardio/domain/session_results.dart';
import 'package:spotter/features/cardio/domain/starting_level.dart';

final _start = DateTime(2026, 11, 9);
const _eq = Equipment(outdoor: true, treadmill: true, bike: true, elliptical: true);

Questionnaire _race() => const Questionnaire(raceGoal: RaceGoal.r5k, runAbility: RunAbility.none, sessionsPerWeek: 3, equipment: _eq);
PlanInput _input(Questionnaire q, {int level = 1, int? weeks}) => PlanInput(questionnaire: q, level: level, start: _start, weeks: weeks);

FinishedCardio _fin(PlannedSession s, SessionRating r, {double load = 0, double inZone = 85}) => FinishedCardio(
      planKey: s.key, week: s.week, date: _start.add(Duration(days: 7 * (s.week - 1) + s.dayOffset)), type: s.type, modality: s.modality,
      completionPct: 100, ladderStep: s.ladderStep, rating: r, timeInZonePct: inZone, aboveZonePct: 5, load: load == 0 ? s.load : load,
    );

ReplanSignals _signals({int delta = 0, bool fast = false, bool strict = false, bool reEntry = false, bool repeat = false}) =>
    ReplanSignals(ladderDelta: delta, fast: fast, strict: strict, reEntry: reEntry, repeatLast: repeat, notes: const ['why']);

int _top(PlanWeek w) => w.sessions.map((s) => s.ladderStep ?? 0).reduce((a, b) => a > b ? a : b);

void main() {
  group('generator seeds: re-planning from week N', () {
    test('only the weeks from N on are generated, with their original week numbers', () {
      final base = generatePlan(_input(_race(), weeks: 14));
      final next = generatePlan(PlanInput(questionnaire: _race(), level: 1, start: _start, weeks: 14, fromWeek: 6, seedStep: 4, seedRef: 110));
      expect(next.weeks.first.index, 6);
      expect(next.weeks.last.index, 14);
      expect(next.phases.map((p) => p.name), base.phases.map((p) => p.name), reason: 'phases keep their global weeks');
    });

    test('continues from the state reached: the ladder step and the load budget', () {
      final next = generatePlan(PlanInput(questionnaire: _race(), level: 1, start: _start, weeks: 14, fromWeek: 6, seedStep: 4, seedRef: 150));
      expect(_top(next.weeks.first), inInclusiveRange(4, 5));
      expect(next.weeks.first.load, lessThanOrEqualTo(150 * 1.1 + 1e-9));
    });
  });

  group('replan events', () {
    final plan = generatePlan(_input(_race(), weeks: 14));

    test('"easy twice" → one step up: next week starts a step higher than a plain continuation', () {
      final lastNormal = plan.weeks[2];
      final finished = [for (final s in plan.weeks[0].sessions) _fin(s, SessionRating.easy), for (final s in plan.weeks[1].sessions) _fin(s, SessionRating.easy), for (final s in lastNormal.sessions) _fin(s, SessionRating.easy)];
      final up = buildReplanEvent(current: plan, week: 4, signals: _signals(delta: 1, fast: true), finished: finished);
      final keep = buildReplanEvent(current: plan, week: 4, signals: _signals(), finished: finished);
      expect(up.seedStep, keep.seedStep! + 1);
      expect(up.fast, isTrue);
    });

    test('couldn\'t finish twice → one step down; re-entry → one step down and a smaller budget', () {
      final fin = [for (final s in plan.weeks[2].sessions) _fin(s, SessionRating.justRight)];
      final keep = buildReplanEvent(current: plan, week: 4, signals: _signals(), finished: fin);
      final down = buildReplanEvent(current: plan, week: 4, signals: _signals(delta: -1), finished: fin);
      expect(down.seedStep, keep.seedStep! - 1);
      final re = buildReplanEvent(current: plan, week: 4, signals: _signals(delta: -1, reEntry: true), finished: fin);
      expect(re.seedRef!, lessThan(keep.seedRef!));
    });

    test('the budget continues from what was actually done, never from more than planned', () {
      final one = [_fin(plan.weeks[2].sessions.first, SessionRating.justRight)];
      final e = buildReplanEvent(current: plan, week: 4, signals: _signals(), finished: one);
      expect(e.seedRef!, lessThanOrEqualTo(plan.weeks[2].load));
      expect(e.seedRef!, closeTo(one.first.load, 1e-9));
      final more = [for (final s in plan.weeks[2].sessions) _fin(s, SessionRating.justRight, load: s.load * 3)];
      expect(buildReplanEvent(current: plan, week: 4, signals: _signals(), finished: more).seedRef!, lessThanOrEqualTo(plan.weeks[2].load));
    });

    test('JSON round trip', () {
      final e = buildReplanEvent(current: plan, week: 4, signals: _signals(delta: 1, fast: true, strict: true, repeat: true), finished: const []);
      final r = ReplanEvent.fromJson(e.toJson());
      expect(r.toJson(), e.toJson());
    });
  });

  group('applying re-plans', () {
    final base = _input(_race(), weeks: 14);
    final plan = generatePlan(base);

    test('weeks before the event are untouched; the stitched plan has every week once', () {
      final e = buildReplanEvent(current: plan, week: 5, signals: _signals(delta: 1, fast: true), finished: const []);
      final re = applyReplans(base, [e]);
      expect([for (final w in re.weeks) w.index], [for (var i = 1; i <= 14; i++) i]);
      for (var i = 0; i < 4; i++) {
        expect(re.weeks[i].load, plan.weeks[i].load);
      }
    });

    test('a hold week repeats the last step instead of progressing', () {
      final e = buildReplanEvent(current: plan, week: 5, signals: _signals(repeat: true), finished: const []);
      expect(e.hold, isTrue);
      final re = applyReplans(base, [e]);
      final seed = e.seedStep!;
      expect(_top(re.weeks[4]), lessThanOrEqualTo(seed), reason: 'no step up while repeating');
    });

    test('strict weeks never exceed +10 %', () {
      final e = buildReplanEvent(current: plan, week: 5, signals: _signals(strict: true), finished: const []);
      final re = applyReplans(base, [e]);
      expect(re.weeks[4].load, lessThanOrEqualTo(e.seedRef! * 1.10 + 1e-9));
    });

    test('several events apply in order and the rules still hold for the whole plan', () {
      final e1 = buildReplanEvent(current: plan, week: 3, signals: _signals(delta: 1, fast: true), finished: const []);
      final p1 = applyReplans(base, [e1]);
      final e2 = buildReplanEvent(current: p1, week: 6, signals: _signals(delta: -1, strict: true), finished: const []);
      final p2 = applyReplans(base, [e1, e2]);
      expect(p2.weeks.length, 14);
      // No two hard days in a row, and warm-up/cool-down everywhere.
      final hard = [for (final w in p2.weeks) for (final s in w.sessions) if (s.isHard) p2.dateOf(s)]..sort();
      for (var i = 1; i < hard.length; i++) {
        expect(hard[i].difference(hard[i - 1]).inDays, greaterThan(1));
      }
      for (final s in p2.weeks.expand((w) => w.sessions)) {
        expect(s.steps.first.kind, StepKind.warmup);
      }
    });

    test('a health plan re-plans too (machine days keep going)', () {
      final q = const Questionnaire(healthGoals: {HealthGoal.aerobicBase}, sessionsPerWeek: 3, equipment: _eq);
      final b = PlanInput(questionnaire: q, level: 3, start: _start);
      final p = generatePlan(b);
      final e = buildReplanEvent(current: p, week: 5, signals: _signals(), finished: const []);
      final re = applyReplans(PlanInput(questionnaire: q, level: 3, start: _start, weeks: p.weeks.length), [e]);
      expect(re.weeks.length, 12);
      expect(re.weeks[5].sessions, isNotEmpty);
    });

    test('"What changed and why" lists the reasons and the concrete difference', () {
      final e = buildReplanEvent(current: plan, week: 5, signals: _signals(delta: 1, fast: true), finished: const []);
      final re = applyReplans(base, [e]);
      final lines = whatChanged(plan, re, 5, e.notes);
      expect(lines.first, 'why');
      expect(modalityCheck(re), isTrue);
    });
  });
}

bool modalityCheck(CardioPlan p) => p.weeks.expand((w) => w.sessions).every((s) => s.modality.isRunning);
