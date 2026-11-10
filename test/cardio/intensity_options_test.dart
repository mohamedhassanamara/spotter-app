import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/domain/adjustments.dart';
import 'package:spotter/features/cardio/domain/intensity_options.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/personas.dart';
import 'package:spotter/features/cardio/domain/plan_generator.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/custom_workout.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/domain/zones.dart';
import 'package:spotter/features/readiness/domain/readiness.dart';

PlannedSession _session(SessionType t, List<StepBlock> blocks, {CardioModality m = CardioModality.treadmill}) =>
    PlannedSession(week: 5, dayOffset: 2, weekday: 3, type: t, modality: m, why: 'x', blocks: blocks);

const _wu = StepBlock([SessionStep(StepKind.warmup, 300, 1, 'easy warm-up')]);
const _cd = StepBlock([SessionStep(StepKind.cooldown, 300, 1, 'easy cool-down')]);
final _steady = _session(SessionType.steadyMachine, [_wu, const StepBlock([SessionStep(StepKind.steady, 1800, 2, 'steady')]), _cd], m: CardioModality.bike);
final _intervals = _session(SessionType.machineIntervals, [
  _wu,
  const StepBlock([SessionStep(StepKind.work, 240, 4, 'hard'), SessionStep(StepKind.recovery, 180, 1, 'easy')], reps: 4),
  _cd,
]);
final _tempo = _session(SessionType.tempo, [_wu, const StepBlock([SessionStep(StepKind.work, 1200, 3, 'tempo')]), _cd]);
final _runWalk = _session(SessionType.runWalk, [
  _wu,
  const StepBlock([SessionStep(StepKind.work, 60, 2, 'run'), SessionStep(StepKind.recovery, 90, 1, 'walk')], reps: 8),
  _cd,
], m: CardioModality.outdoorRun);

IntensityOptions _opts(PlannedSession s, {IntensityContext? ctx}) => buildIntensityOptions(s, ctx ?? const IntensityContext());

void main() {
  group('three intensity options', () {
    test('nothing to adjust: Optimized merges into Planned, labelled "Planned (you\'re good to go)"', () {
      final o = _opts(_steady, ctx: IntensityContext(adjustedSession: _steady));
      expect(o.merged, isTrue);
      expect(o.options.map((x) => x.kind), [Intensity.planned, Intensity.push]);
      expect(o.defaultKind, Intensity.planned);
      expect(o.defaultOption.label, "Planned (you're good to go)");
      expect(o.of(Intensity.optimized).kind, Intensity.planned, reason: 'a merged Optimized is the Planned card');
    });

    test('a hard session on a red day: Optimized is the easy version, with a one-line why, and is the default', () {
      final adj = adjustForToday(_intervals, q: personaQ(), readiness: ReadinessBand.red, readinessScore: 45);
      final o = _opts(_intervals, ctx: IntensityContext(adjustedSession: adj.session, adjustedReason: adj.reason, redReadiness: true));
      expect(o.merged, isFalse);
      expect(o.defaultKind, Intensity.optimized);
      final opt = o.of(Intensity.optimized);
      expect(opt.session.isHard, isFalse);
      expect(opt.loadPct, lessThan(0));
      expect(opt.why, contains('readiness is red'));
      expect(opt.why!.contains('\n'), isFalse);
      // Push harder stays selectable on a red day, with a clear warning; the default stays Optimized.
      final push = o.of(Intensity.push);
      expect(push.warning, contains('red'));
      expect(o.options.any((x) => x.kind == Intensity.push), isTrue);
    });

    test('very low readiness (rest day) still offers an easy recovery as Optimized', () {
      final adj = adjustForToday(_intervals, q: personaQ(), readiness: ReadinessBand.red, readinessScore: 20);
      expect(adj.rest, isTrue);
      final o = _opts(_intervals, ctx: IntensityContext(adjustedSession: adj.session, adjustedReason: adj.reason, adjustedRest: true, redReadiness: true));
      expect(o.of(Intensity.optimized).session.type, SessionType.recovery);
      expect(o.defaultKind, Intensity.optimized);
    });

    test('Push harder on intervals: exactly one extra interval, zones untouched', () {
      final p = _opts(_intervals).of(Intensity.push);
      expect(p.lever, PushLever.extraInterval);
      expect(p.session.blocks[1].reps, 5);
      expect(p.session.steps.map((s) => s.zone).toSet(), _intervals.steps.map((s) => s.zone).toSet());
      expect(p.loadPct, greaterThan(0));
    });

    test('Push harder on a tempo block: at most +15% time in the target zone', () {
      final p = _opts(_tempo).of(Intensity.push);
      expect(p.lever, PushLever.moreTime);
      final extra = p.session.seconds / _tempo.seconds - 1;
      expect(extra, greaterThan(0));
      final targetBefore = 1200, targetAfter = p.session.steps.where((s) => s.zone == 3).fold(0, (a, s) => a + s.seconds);
      expect(targetAfter / targetBefore - 1, lessThanOrEqualTo(PushConfig.maxExtraTime + 1e-9));
    });

    test('Push harder on a steady session: the upper half of the zone, never another zone, never above zone 4', () {
      final p = _opts(_steady).of(Intensity.push);
      expect(p.lever, PushLever.higherInZone);
      expect(p.rangeBias, PushConfig.zoneBias);
      expect(p.session.steps.map((s) => s.zone), _steady.steps.map((s) => s.zone));
      expect(p.session.steps.every((s) => s.zone <= 4), isTrue);
      final zones = HrZones.compute(restingHr: 60, maxHr: 190);
      final w = buildCustomWorkout(p.session, zones, rangeBias: p.rangeBias);
      final z2 = zones.zone(2);
      final steadyStep = w.blocks.first.steps.first;
      expect(steadyStep.hrLow, greaterThan(z2.low));
      expect(steadyStep.hrHigh, z2.high);
      expect(w.warmup!.hrLow, zones.zone(1).low, reason: 'only the work is pushed');
    });

    test('Push harder on walk-run: one more run only when it stays within +15% of the run time', () {
      final p = _opts(_runWalk).of(Intensity.push);
      expect(p.lever, PushLever.moreTime);
      expect(p.session.blocks[1].reps, 9);
      // 60 s of 480 s is 12.5%: fits. With 6 reps (16.7%) it does not, so nothing is added.
      final short = _session(SessionType.runWalk, [_wu, const StepBlock([SessionStep(StepKind.work, 60, 2, 'run'), SessionStep(StepKind.recovery, 90, 1, 'walk')], reps: 6), _cd]);
      final q = _opts(short).of(Intensity.push);
      expect(q.capped, isTrue);
      expect(q.session.blocks[1].reps, 6);
    });

    test('no extra hard work the day before or on a leg day', () {
      final p = _opts(_intervals, ctx: const IntensityContext(hardAllowed: false)).of(Intensity.push);
      expect(p.capped, isTrue);
      expect(p.session.blocks[1].reps, 4);
      expect(p.why, contains('leg day'));
    });

    test('the weekly load cap holds: over the cap, Push harder is capped to Planned and says so', () {
      final base = _intervals.load;
      final over = _opts(_intervals, ctx: IntensityContext(weekLoadOthers: 100, weekLoadCap: 100 + base + 1));
      final p = over.of(Intensity.push);
      expect(p.capped, isTrue);
      expect(p.session.seconds, _intervals.seconds);
      expect(p.loadPct, 0);
      expect(p.why, contains('cap'));
      // Under the cap it applies, and shows what it does to the week.
      final under = _opts(_intervals, ctx: IntensityContext(weekLoadOthers: 100, weekLoadCap: 100 + base * 2));
      expect(under.of(Intensity.push).capped, isFalse);
      expect(under.of(Intensity.push).weekLoad, greaterThan(100 + base));
      expect(under.of(Intensity.push).weekLoad, lessThanOrEqualTo(100 + base * 2));
    });

    test('weekly cap rule: +10%, or +15 points when that is more', () {
      expect(weeklyLoadCap(200), closeTo(220, 1e-9));
      expect(weeklyLoadCap(50), closeTo(65, 1e-9));
    });

    test('machine conversion keeps the "faster / slower" wording', () {
      final o = onMachine(_opts(_runWalk).of(Intensity.push), CardioModality.bike);
      expect(o.session.steps.map((s) => s.label), containsAll(['faster', 'slower']));
    });

    test('persona 1: the three options of a real plan session', () {
      final plan = generatePlan(cardioPersonas[0].input);
      final s = plan.weeks[3].sessions.first;
      final o = _opts(s, ctx: IntensityContext(weekLoadOthers: plan.weeks[3].load - s.load, weekLoadCap: weeklyLoadCap(plan.weeks[2].load)));
      expect(o.options.length, greaterThanOrEqualTo(2));
      expect(o.of(Intensity.planned).session.seconds, s.seconds);
    });
  });

  group('the workout sent to the Watch', () {
    final zones = HrZones.compute(restingHr: 60, maxHr: 190);

    test('warm-up, blocks with heart-rate ranges, cool-down; the right activity per machine', () {
      final w = buildCustomWorkout(_intervals, zones);
      expect(w.warmup!.hrLow, zones.zone(1).low);
      expect(w.blocks.single.reps, 4);
      expect(w.blocks.single.steps.map((s) => s.zone), [4, 1]);
      expect(w.blocks.single.steps.first.hrLow, zones.zone(4).low);
      expect(w.cooldown, isNotNull);
      expect(w.seconds, _intervals.seconds);
      expect(w.flat.length, 2 + 8);
      expect(workoutActivityFor(CardioModality.outdoorRun), 'running');
      expect(buildCustomWorkout(_runWalk, zones).indoor, isFalse);
      expect(buildCustomWorkout(_intervals, zones).indoor, isTrue);
      expect(workoutActivityFor(CardioModality.bike), 'cycling');
      expect(workoutActivityFor(CardioModality.stairMachine), 'stairs');
      expect(workoutActivityFor(CardioModality.elliptical), 'elliptical');
    });

    test('steps that go by effort carry no alert', () {
      final sprint = _session(SessionType.sprints, [_wu, const StepBlock([SessionStep(StepKind.work, 10, 5, 'sprint', byEffort: true)], reps: 6), _cd]);
      expect(buildCustomWorkout(sprint, zones).blocks.single.steps.single.hrLow, isNull);
    });
  });
}

Questionnaire personaQ() => cardioPersonas[0].questionnaire;
