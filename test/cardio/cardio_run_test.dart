import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/domain/cardio_run.dart';
import 'package:spotter/features/cardio/domain/max_hr.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/zones.dart';

final _at = DateTime(2026, 12, 28, 18);
DateTime _t(int s) => _at.add(Duration(seconds: s));
final _zones = HrZones.compute(restingHr: 60, maxHr: 190);

/// Warm-up 60 s, hard 120 s, recovery 60 s, cool-down 60 s.
CardioRun _run() => buildRun(
      PlannedSession(week: 1, dayOffset: 0, weekday: 1, type: SessionType.intervals, modality: CardioModality.bike, why: '', blocks: const [
        StepBlock([SessionStep(StepKind.warmup, 60, 1, 'easy warm-up')]),
        StepBlock([SessionStep(StepKind.work, 120, 4, 'hard'), SessionStep(StepKind.recovery, 60, 1, 'easy')]),
        StepBlock([SessionStep(StepKind.cooldown, 60, 1, 'easy cool-down')]),
      ]),
      _zones,
      id: 'c-1',
      at: _at,
      key: 'w1-d0',
    );

void main() {
  test('intervals are counted in rounds, as the hills of the picture; the rest of a session is not', () {
    const work = SessionStep(StepKind.work, 120, 4, 'hard'), easy = SessionStep(StepKind.recovery, 120, 1, 'easy');
    final r = buildRun(
      PlannedSession(week: 1, dayOffset: 0, weekday: 1, type: SessionType.intervals, modality: CardioModality.treadmill, why: '', blocks: const [
        StepBlock([SessionStep(StepKind.warmup, 300, 1, 'easy')]),
        StepBlock([work, easy, work, easy, work, easy]),
        StepBlock([SessionStep(StepKind.cooldown, 300, 1, 'easy')]),
      ]),
      _zones,
      id: 'c-2',
      at: _at,
      key: 'w1-d1',
    );
    expect([for (var i = 0; i < r.steps.length; i++) r.roundAt(i)?.round], [null, 1, 1, 2, 2, 3, 3, null]);
    expect(r.roundAt(4)!.of, 3);
    expect(_run().roundAt(1), isNull, reason: 'one hard part is no round');
  });

  test('the clock says which step it is, how long is left and what comes next', () {
    final r = _run();
    expect((r.totalSeconds, r.activity, r.indoor), (300, 'cycling', true));
    var p = r.at(_t(0));
    expect((p.index, p.secondsLeft, p.next!.name, p.isOver), (0, 60, 'Hard', false));
    p = r.at(_t(59));
    expect((p.index, p.secondsLeft), (0, 1));
    p = r.at(_t(60));
    expect((p.index, p.secondsIn, p.secondsLeft), (1, 0, 120));
    p = r.at(_t(299));
    expect((p.index, p.next), (3, null));
    p = r.at(_t(330));
    expect((p.isOver, p.over), (true, 30));
  });

  test('a pause stops it, and skipping moves the plan but is not work done', () {
    var r = _run().pause(_t(30));
    expect(r.at(_t(500)).secondsLeft, 30);
    r = r.resume(_t(500));
    expect(r.activeSeconds(_t(510)), 40);
    r = r.skip(r.at(_t(510)).secondsLeft);
    expect((r.at(_t(510)).index, r.at(_t(510)).secondsLeft), (1, 120));
    expect(r.activeSeconds(_t(510)), 40);
    expect(r.completionPct(_t(510)), closeTo(13.3, 0.1));
    expect(r.pause(_t(520)).pause(_t(600)).pausedAt, _t(520), reason: 'a second pause changes nothing');
    expect(r.pause(_t(520)).activeSeconds(_t(900)), 50);
  });

  test('it survives being written down', () {
    final r = _run().pause(_t(30)).resume(_t(45)).skip(10).pause(_t(100)), back = CardioRun.fromJson(r.toJson())!;
    expect(back.toJson(), r.toJson());
    expect(back.at(_t(400)).index, r.at(_t(400)).index);
    expect(CardioRun.fromJson({'id': 'x'}), isNull);
    expect(CardioRun.fromJson('x'), isNull);
  });

  test('too low is only said where work is asked; a hard step is met by going over it, an easy one is not', () {
    final hard = _run().steps[1], easy = _run().steps[2];
    expect(paceOf(hard, hard.low! - 5), RunPace.low);
    expect(paceOf(hard, hard.high! + 1), RunPace.high);
    expect(reachesTarget(hard, hard.high! + 1), isTrue);
    expect(overTarget(hard, hard.high! + 1), isFalse);
    expect(paceOf(easy, 70), RunPace.right, reason: 'resting is what it is for');
    expect(overTarget(easy, easy.high! + 1), isTrue);
    expect(paceOf(easy, null), RunPace.none);
  });

  test('measured from Health: a pause is left out, each reading counts for the step it fell in, and a few glances are not a session', () {
    final r = _run().pause(_t(60)).resume(_t(120)), hard = r.steps[1];
    final marks = <RunMark>[(at: _at, plan: 0, moving: true), (at: _t(60), plan: 60, moving: false), (at: _t(120), plan: 60, moving: true)];
    // Rest-like while warming up and paused, right on target in the hard part.
    final samples = [
      for (var s = 0; s < 120; s += 5) HrSample(_t(s), 126),
      for (var s = 120; s < 240; s += 5) HrSample(_t(s), hard.low! + 3),
    ];
    final m = measureRun(r, marks, samples, _t(240))!;
    expect(m.zoneSeconds, [60, 0, 0, 120, 0]);
    expect((m.target, m.inRange, m.above), (120, 120, 0));
    expect(m.average, closeTo((126 * 60 + (hard.low! + 3) * 120) / 180, 0.5));
    expect(measureRun(r, marks, samples.take(3).toList(), _t(240)), isNull);
  });

  test('stats from a watch: too little time with a target says nothing about hitting it', () {
    final s = RunStats.fromJson({'avg': 150, 'zones': [0, 10, 0, 0, 0], 'tgt': 40, 'in': 40, 'hr': [1, 2]});
    expect((s.average, s.hasHeart, s.inPct, s.max), (150, true, null, null));
    expect(RunStats.fromJson(const {}).hasHeart, isFalse);
  });
}
