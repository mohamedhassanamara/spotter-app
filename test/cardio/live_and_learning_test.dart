import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/domain/engine_rank.dart';
import 'package:spotter/features/cardio/domain/level_learning.dart';
import 'package:spotter/features/cardio/domain/live_session.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/zones.dart';

final _zones = HrZones.compute(restingHr: 60, maxHr: 190); // Z1 125-138, Z2 138-151, Z3 151-164
final _today = DateTime(2026, 11, 20);

LevelObservation _o(double level, double hr, int daysAgo, {CardioModality m = CardioModality.bike, double minutes = 15}) =>
    LevelObservation(modality: m, level: level, avgHr: hr, date: _today.subtract(Duration(days: daysAgo)), minutes: minutes);

PlannedSession _runWalk() => PlannedSession(
      week: 1, dayOffset: 0, weekday: 1, type: SessionType.runWalk, modality: CardioModality.outdoorRun, ladderStep: 2, why: 'x',
      blocks: [
        const StepBlock([SessionStep(StepKind.warmup, 300, 1, 'easy warm-up')]),
        const StepBlock([SessionStep(StepKind.work, 60, 2, 'run'), SessionStep(StepKind.recovery, 120, 1, 'walk')], reps: 2),
        const StepBlock([SessionStep(StepKind.cooldown, 300, 1, 'easy cool-down')]),
      ],
    );

void main() {
  levelStretchTests();
  group('level learning', () {
    test('typical HR per level is the minutes-weighted mean; short stretches are ignored', () {
      final t = LevelTable([_o(7, 146, 3), _o(7, 150, 6), _o(7, 190, 1, minutes: 2), _o(9, 165, 2)]);
      expect(t.typicalHr(CardioModality.bike, 7), closeTo(148, 1e-9));
      expect(t.typicalHr(CardioModality.bike, 9), 165);
      expect(t.typicalHr(CardioModality.bike, 3), isNull);
      expect(t.typicalHr(CardioModality.elliptical, 7), isNull, reason: 'per machine');
    });

    test('suggests the level that kept you in the zone: "Last time Level 7 kept you …"', () {
      final t = LevelTable([_o(5, 130, 9), _o(7, 146, 3), _o(9, 168, 2)]);
      final s = t.suggestLevel(CardioModality.bike, 2, _zones)!;
      expect(s.level, 7);
      expect(s.text, contains('Level 7'));
      expect(t.suggestLevel(CardioModality.bike, 4, _zones)!.level, 9);
    });

    test('no suggestion without data, or when nothing observed is near the zone', () {
      expect(LevelTable(const []).suggestLevel(CardioModality.bike, 2, _zones), isNull);
      expect(LevelTable([_o(3, 100, 2)]).suggestLevel(CardioModality.bike, 2, _zones), isNull);
    });

    test('running uses speed in km/h', () {
      final t = LevelTable([_o(8.5, 147, 2, m: CardioModality.treadmill)]);
      expect(t.suggestLevel(CardioModality.treadmill, 2, _zones)!.text, contains('8.5 km/h'));
    });

    test('only the latest observations per level are kept', () {
      final t = LevelTable([for (var i = 0; i < 9; i++) _o(7, i < 5 ? 150 : 100, i)]);
      expect(t.typicalHr(CardioModality.bike, 7), 150, reason: 'the five most recent');
    });

    test('efficiency: a higher level at the same easy HR is an improvement; the Engine bonus is capped at half a level', () {
      final zonesBy = {for (final m in CardioModality.values) m: _zones};
      final obs = [_o(6, 145, 50), _o(6, 145, 40), _o(7, 145, 20), _o(7.5, 145, 5)];
      final t = efficiencyTrends(obs, zonesBy, _today);
      expect(t, hasLength(1));
      expect(t.first.up, isTrue);
      expect(t.first.deltaPct, greaterThan(10));
      expect(engineBonusLevels(t), inInclusiveRange(0.2, 0.5));
      final huge = efficiencyTrends([_o(4, 145, 50), _o(8, 145, 5)], zonesBy, _today);
      expect(engineBonusLevels(huge), 0.5);
    });

    test('no bonus for a decline, for one data point, or for sessions older than 8 weeks', () {
      final zonesBy = {for (final m in CardioModality.values) m: _zones};
      expect(engineBonusLevels(efficiencyTrends([_o(8, 145, 40), _o(6, 145, 5)], zonesBy, _today)), 0);
      expect(efficiencyTrends([_o(8, 145, 5)], zonesBy, _today), isEmpty);
      expect(efficiencyTrends([_o(6, 145, 90), _o(8, 145, 80)], zonesBy, _today), isEmpty);
      expect(engineBonusLevels(const []), 0);
    });

    test('same level but a lower HR counts as more efficient', () {
      final a = levelAtZone2(_o(7, 150, 1), _zones), b = levelAtZone2(_o(7, 140, 1), _zones);
      expect(b, greaterThan(a));
    });
  });

  group('live session timeline (works with timers alone)', () {
    test('step at a given second, time left, what is next', () {
      final s = _runWalk(); // warm-up 300, (run 60, walk 120) × 2, cool-down 300 = 960 s
      expect(s.seconds, 960);
      var l = liveStepAt(s, 0);
      expect(l.step.label, 'easy warm-up');
      expect(l.secondsLeft, 300);
      expect(l.next!.label, 'run');
      l = liveStepAt(s, 310);
      expect(l.step.label, 'run');
      expect(l.secondsLeft, 50);
      expect(l.secondsIn, 10);
      expect(l.next!.label, 'walk');
      expect(l.totalLeft, 650);
      l = liveStepAt(s, 959);
      expect(l.step.label, 'easy cool-down');
      expect(l.next, isNull);
      expect(liveStepAt(s, 960).finished, isTrue);
    });

    test('cues: step changes, a 10 s heads-up, and the end; none repeated across intervals', () {
      final s = _runWalk();
      final all = cuesBetween(s, -1, 960);
      expect(all.where((c) => c.kind == CueKind.stepStart).length, 5, reason: 'run, walk, run, walk, cool-down');
      expect(all.last.kind, CueKind.finished);
      expect(all.last.atSecond, 960);
      final warn = all.where((c) => c.kind == CueKind.almostDone).first;
      expect(warn.atSecond, 290);
      // Splitting the interval never duplicates or drops a cue.
      final split = [...cuesBetween(s, -1, 400), ...cuesBetween(s, 400, 960)];
      expect(split.map((c) => (c.kind, c.atSecond)).toList(), all.map((c) => (c.kind, c.atSecond)).toList());
    });

    test('guidance: run segments above the range say walk until HR drops', () {
      final run = const SessionStep(StepKind.work, 60, 2, 'run');
      expect(guidance(step: run, zones: _zones, bpm: 160, ladderStep: 7).hint, HrHint.tooHigh);
      expect(guidance(step: run, zones: _zones, bpm: 160, ladderStep: 7).text, contains('Walk until'));
      expect(guidance(step: run, zones: _zones, bpm: 160, ladderStep: 2).hint, HrHint.inRange, reason: 'Zone 3 tolerated on steps 1–4');
      expect(guidance(step: run, zones: _zones, bpm: 145, ladderStep: 7).hint, HrHint.inRange);
      expect(guidance(step: run, zones: _zones, bpm: 120, ladderStep: 7).hint, HrHint.tooLow);
    });

    test('guidance is honest without a reading, and sprints are judged by effort', () {
      expect(guidance(step: const SessionStep(StepKind.steady, 600, 2, 'steady'), zones: _zones, bpm: null).text, contains('No heart rate'));
      const sprint = SessionStep(StepKind.work, 10, 5, 'all-out sprint', byEffort: true);
      expect(guidance(step: sprint, zones: _zones, bpm: 170).text, contains('effort'));
      const rest = SessionStep(StepKind.recovery, 120, 1, 'easy spin', byEffort: true, gateZone: 2);
      expect(guidance(step: rest, zones: _zones, bpm: 160).hint, HrHint.tooHigh);
      expect(guidance(step: rest, zones: _zones, bpm: 140).hint, HrHint.inRange);
    });
  });

  group('Engine rank scoring', () {
    test('tier bands: Spark <20, Ember 20–40, Flame 40–60, Blaze 60–75, Inferno 75–90, Nova 90–97, Supernova 97+', () {
      expect(engineRankFromPercentile(5).tier, EngineTier.spark);
      expect(engineRankFromPercentile(20).tier, EngineTier.ember);
      expect(engineRankFromPercentile(39.9).tier, EngineTier.ember);
      expect(engineRankFromPercentile(40).tier, EngineTier.flame);
      expect(engineRankFromPercentile(60).tier, EngineTier.blaze);
      expect(engineRankFromPercentile(75).tier, EngineTier.inferno);
      expect(engineRankFromPercentile(90).tier, EngineTier.nova);
      expect(engineRankFromPercentile(97).tier, EngineTier.supernova);
      expect(engineRankFromPercentile(99.9).tier, EngineTier.supernova);
    });

    test('levels split each band evenly: I / II / III, heat 0–100 inside a level', () {
      // Ember 20–40: thirds at 26.67 and 33.33.
      expect(engineRankFromPercentile(20).level, 1);
      expect(engineRankFromPercentile(25).level, 1);
      expect(engineRankFromPercentile(30).level, 2);
      expect(engineRankFromPercentile(36).level, 3);
      final r = engineRankFromPercentile(30);
      expect(r.heat, closeTo(50, 1));
      expect(r.name, 'Ember II');
      expect(r.progressLabel, startsWith('Ember II · 50°'));
      expect(engineRankFromPercentile(20).heat, closeTo(0, 1e-6));
    });

    test('Supernova has no levels', () {
      final r = engineRankFromPercentile(98.5);
      expect(r.level, isNull);
      expect(r.name, 'Supernova');
      expect(r.heat, greaterThan(0));
    });

    test('the efficiency bonus moves the rank by at most half a level and never past the top', () {
      final base = engineRankFromPercentile(30), plus = engineRankFromPercentile(30, bonusLevels: 0.5), over = engineRankFromPercentile(30, bonusLevels: 5);
      expect(plus.position - base.position, closeTo(0.5, 1e-9));
      expect(over.position, plus.position);
      expect(engineRankFromPercentile(100, bonusLevels: 0.5).tier, EngineTier.supernova);
    });

    test('higher percentile never lowers the rank', () {
      var last = -1.0;
      for (var p = 0.0; p <= 100; p += 0.5) {
        final r = engineRankFromPercentile(p);
        expect(r.position, greaterThanOrEqualTo(last));
        last = r.position;
      }
    });

    test('ordinal for peak comparisons', () {
      expect(engineRankFromPercentile(1).ordinal, 0);
      expect(engineRankFromPercentile(99).ordinal, greaterThan(engineRankFromPercentile(50).ordinal));
    });
  });
}

void levelStretchTests() {
  group('level stretches', () {
    List<({int sec, double bpm})> hr(int to, double Function(int) f) => [for (var s = 0; s < to; s += 5) (sec: s, bpm: f(s))];
    test('a stretch per level change, settling time skipped, short stretches ignored', () {
      final stretches = levelStretches(
        marks: const [LevelMark(300, 6), LevelMark(900, 7), LevelMark(1020, 8)],
        hr: hr(1500, (s) => s < 420 ? 120 : s < 900 ? 140 : 160),
        endSecond: 1500,
      );
      expect(stretches.map((x) => x.level), [6, 8], reason: 'level 7 lasted 2 min: ignored');
      expect(stretches.first.avgHr, 140);
      expect(stretches.first.minutes, 10);
      expect(stretches.last.minutes, 8);
    });
    test('no heart rate, no learning', () {
      expect(levelStretches(marks: const [LevelMark(0, 6)], hr: const [], endSecond: 1200), isEmpty);
    });
  });
}
