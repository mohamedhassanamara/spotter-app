import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/domain/max_hr.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/session_results.dart';
import 'package:spotter/features/cardio/domain/zones.dart';

final _zones = HrZones.compute(restingHr: 60, maxHr: 190); // Z1 125-138, Z2 138-151, Z3 151-164, Z4 164-177, Z5 177-190
final _t0 = DateTime(2026, 11, 9, 7);

PlannedSession _steady(int mainMin, {int? ladder}) => PlannedSession(
      week: 1, dayOffset: 0, weekday: 1, type: SessionType.steadyMachine, modality: CardioModality.bike,
      blocks: [
        const StepBlock([SessionStep(StepKind.warmup, 300, 1, 'easy warm-up')]),
        StepBlock([SessionStep(StepKind.steady, mainMin * 60, 2, 'steady')]),
        const StepBlock([SessionStep(StepKind.cooldown, 300, 1, 'easy cool-down')]),
      ],
      why: 'x',
      ladderStep: ladder,
    );

/// One sample every 5 s, bpm from [f] of the elapsed seconds.
List<HrSample> _samples(int seconds, double Function(int s) f) => [for (var s = 0; s < seconds; s += 5) HrSample(_t0.add(Duration(seconds: s)), f(s))];

void main() {
  group('session results', () {
    test('perfect steady session: 100% complete, ~100% in zone, load from the zones reached', () {
      final s = _steady(20);
      final samples = _samples(s.seconds, (t) => t < 300 ? 130 : t < 1500 ? 145 : 130);
      final r = computeResult(session: s, zones: _zones, samples: samples, start: _t0, elapsedSeconds: s.seconds.toDouble());
      expect(r.completionPct, 100);
      expect(r.timeInZonePct, closeTo(100, 0.5));
      expect(r.aboveZonePct, closeTo(0, 0.5));
      expect(r.avgHr, closeTo(140, 1));
      expect(r.load, closeTo(10 * 1 + 20 * 2, 1.5));
    });

    test('HR above the zone most of the time is detected', () {
      final s = _steady(20);
      final r = computeResult(session: s, zones: _zones, samples: _samples(s.seconds, (t) => t < 300 ? 130 : 158), start: _t0, elapsedSeconds: s.seconds.toDouble());
      expect(r.aboveZonePct, greaterThan(50));
      expect(r.timeInZonePct, lessThan(40));
    });

    test('completion % when stopping early', () {
      final s = _steady(20);
      final r = computeResult(session: s, zones: _zones, samples: const [], start: _t0, elapsedSeconds: s.seconds * 0.6);
      expect(r.completionPct, closeTo(60, 1e-9));
      expect(r.timeInZonePct, isNull, reason: 'no HR');
      expect(r.load, closeTo(s.load * 0.6, 1e-9), reason: 'load from the plan × completion without HR');
    });

    test('HR drift on a steady session: second half vs first half', () {
      final s = _steady(30);
      final samples = _samples(s.seconds, (t) => t < 300 ? 125 : 140 + (t - 300) / (s.seconds - 300) * 10);
      final r = computeResult(session: s, zones: _zones, samples: samples, start: _t0, elapsedSeconds: s.seconds.toDouble());
      expect(r.hrDriftPct, isNotNull);
      expect(r.hrDriftPct!, inInclusiveRange(2, 8));
      final flat = computeResult(session: s, zones: _zones, samples: _samples(s.seconds, (t) => t < 300 ? 125 : 145), start: _t0, elapsedSeconds: s.seconds.toDouble());
      expect(flat.hrDriftPct!.abs(), lessThan(0.5));
    });

    test('drift needs a steady block of at least 20 minutes', () {
      final s = _steady(15);
      final r = computeResult(session: s, zones: _zones, samples: _samples(s.seconds, (t) => 140), start: _t0, elapsedSeconds: s.seconds.toDouble());
      expect(r.hrDriftPct, isNull);
    });

    test('a spike does not become the max HR', () {
      final s = _steady(20);
      final samples = _samples(s.seconds, (t) => t == 600 ? 210 : 145);
      final r = computeResult(session: s, zones: _zones, samples: samples, start: _t0, elapsedSeconds: s.seconds.toDouble());
      expect(r.maxHr, 145);
    });

    test('run-walk: walks target Zone 1, runs Zone 2 (Zone 3 tolerated on steps 1–4)', () {
      final s = PlannedSession(
        week: 1, dayOffset: 0, weekday: 1, type: SessionType.runWalk, modality: CardioModality.outdoorRun, ladderStep: 2,
        blocks: [
          const StepBlock([SessionStep(StepKind.work, 60, 2, 'run'), SessionStep(StepKind.recovery, 120, 1, 'walk')], reps: 4),
        ],
        why: 'x',
      );
      // Runs at 155 (Zone 3), walks at 130 (Zone 1).
      final samples = _samples(s.seconds, (t) => (t % 180) < 60 ? 155 : 130);
      final tolerant = computeResult(session: s, zones: _zones, samples: samples, start: _t0, elapsedSeconds: s.seconds.toDouble());
      expect(tolerant.timeInZonePct, closeTo(100, 1));
      final strict = computeResult(session: s.copyWith().runtimeType == PlannedSession ? PlannedSession(week: 1, dayOffset: 0, weekday: 1, type: s.type, modality: s.modality, blocks: s.blocks, why: 'x', ladderStep: 7) : s, zones: _zones, samples: samples, start: _t0, elapsedSeconds: s.seconds.toDouble());
      expect(strict.timeInZonePct, lessThan(80), reason: 'Zone 3 is not tolerated after step 4');
    });

    test('sprint work is judged by effort, not HR', () {
      final s = PlannedSession(
        week: 1, dayOffset: 0, weekday: 1, type: SessionType.sprints, modality: CardioModality.bike,
        blocks: [
          StepBlock([const SessionStep(StepKind.work, 10, 5, 'all-out sprint', byEffort: true), const SessionStep(StepKind.recovery, 60, 1, 'easy spin', byEffort: true)], reps: 3),
        ],
        why: 'x',
      );
      final r = computeResult(session: s, zones: _zones, samples: _samples(s.seconds, (t) => 120), start: _t0, elapsedSeconds: s.seconds.toDouble());
      expect(r.timeInZonePct, isNull);
    });

    test('1-minute HR recovery from samples after the end', () {
      final end = _t0.add(const Duration(minutes: 30));
      final samples = [
        for (var s = -10; s <= 90; s += 5) HrSample(end.add(Duration(seconds: s)), s <= 0 ? 160 : 160 - s * 0.4),
      ];
      expect(hrRecoveryFromSamples(samples, end), closeTo(24, 1.5));
      expect(hrRecoveryFromSamples(const [], end), isNull);
      expect(hrRecoveryFromSamples([HrSample(end, 150)], end), isNull);
    });
  });
}
