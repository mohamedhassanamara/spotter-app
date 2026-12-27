import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/domain/max_hr.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/starting_level.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';
import 'package:spotter/features/cardio/domain/zones.dart';
import 'package:spotter/features/cardio/data/cardio_plan.dart';
import 'package:spotter/features/readiness/domain/metrics_aggregator.dart';

final _now = DateTime(2026, 11, 7);

WorkoutHr _workout(DateTime start, List<double> bpm, {int step = 10}) =>
    WorkoutHr(start, [for (final (i, b) in bpm.indexed) HrSample(start.add(Duration(seconds: i * step)), b)]);

void main() {
  group('max HR', () {
    test('Tanaka 208 - 0.7 x age', () {
      expect(tanakaMaxHr(25), 191); // 190.5 rounds up
      expect(tanakaMaxHr(40), 180);
    });

    test('no data: Tanaka', () {
      final e = estimateMaxHr(age: 40, workouts: const [], now: _now);
      expect((e.bpm, e.source), (180, MaxHrSource.tanaka));
    });

    test('a single-sample spike is ignored', () {
      final samples = _workout(_now.subtract(const Duration(days: 5)), [150, 152, 210, 151, 150, 149, 150, 151]);
      expect(sustainedPeak(samples.samples), 150);
    });

    test('sustained peak is the best rolling minimum', () {
      final w = _workout(_now.subtract(const Duration(days: 5)), [140, 170, 172, 171, 173, 170, 160]);
      expect(sustainedPeak(w.samples), 170);
    });

    test('gaps break a run', () {
      final w = WorkoutHr(_now, [
        for (var i = 0; i < 3; i++) HrSample(_now.add(Duration(seconds: i * 10)), 180),
        for (var i = 0; i < 3; i++) HrSample(_now.add(Duration(seconds: 300 + i * 10)), 180),
      ]);
      expect(sustainedPeak(w.samples), isNull);
    });

    test('observed max from 3+ workouts wins; old workouts ignored', () {
      final ws = [
        _workout(_now.subtract(const Duration(days: 10)), List.filled(10, 178)),
        _workout(_now.subtract(const Duration(days: 20)), List.filled(10, 170)),
        _workout(_now.subtract(const Duration(days: 30)), List.filled(10, 165)),
        _workout(_now.subtract(const Duration(days: 300)), List.filled(10, 200)),
      ];
      final e = estimateMaxHr(age: 40, workouts: ws, now: _now);
      expect((e.bpm, e.source), (178, MaxHrSource.workouts));
    });

    test('easy-only workouts fall back to Tanaka', () {
      final ws = [for (var i = 1; i <= 4; i++) _workout(_now.subtract(Duration(days: i)), List.filled(10, 140))];
      expect(estimateMaxHr(age: 30, workouts: ws, now: _now).source, MaxHrSource.tanaka);
    });

    test('observed is capped above Tanaka; manual overrides everything', () {
      final ws = [for (var i = 1; i <= 4; i++) _workout(_now.subtract(Duration(days: i)), List.filled(10, 220))];
      expect(estimateMaxHr(age: 40, workouts: ws, now: _now).bpm, 200);
      expect(estimateMaxHr(age: 40, workouts: ws, now: _now, manual: 185).bpm, 185);
    });
  });

  group('zones', () {
    test('Karvonen bounds, RHR 60 / max 190', () {
      final z = HrZones.compute(restingHr: 60, maxHr: 190);
      expect([for (final x in z.zones) (x.low, x.high)], [(125, 138), (138, 151), (151, 164), (164, 177), (177, 190)]);
    });

    test('bike shifts down by the offset; stair and elliptical use running zones', () {
      final run = const BodyZones(restingHr: 60, maxHr: 190).of(CardioModality.treadmill);
      final bike = const BodyZones(restingHr: 60, maxHr: 190).of(CardioModality.bike);
      final stair = const BodyZones(restingHr: 60, maxHr: 190).of(CardioModality.stairMachine);
      final ell = const BodyZones(restingHr: 60, maxHr: 190).of(CardioModality.elliptical);
      expect(bike.zone(2).low, run.zone(2).low - 7);
      expect(bike.zone(5).high, 183);
      expect(stair.zones.map((z) => z.low), run.zones.map((z) => z.low));
      expect(ell.zones.map((z) => z.high), run.zones.map((z) => z.high));
      expect(const BodyZones(restingHr: 60, maxHr: 190, bikeOffset: 10).of(CardioModality.bike).zone(1).low, 115);
    });

    test('zoneOf', () {
      final z = HrZones.compute(restingHr: 60, maxHr: 190);
      expect(z.zoneOf(140)!.number, 2);
      expect(z.zoneOf(190)!.number, 5);
      expect(z.zoneOf(100), isNull);
    });

    test('RHR is the 7-day mean; weekly recalculation', () {
      final s = [
        TimedValue(_now.subtract(const Duration(days: 1)), _now, 60),
        TimedValue(_now.subtract(const Duration(days: 3)), _now, 64),
        TimedValue(_now.subtract(const Duration(days: 20)), _now, 90),
      ];
      expect(restingHrForZones(s, _now), 62);
      expect(restingHrForZones(const [], _now), 65);
      expect(zonesNeedRecalc(null, _now), isTrue);
      expect(zonesNeedRecalc(_now.subtract(const Duration(days: 6)), _now), isFalse);
      expect(zonesNeedRecalc(_now.subtract(const Duration(days: 7)), _now), isTrue);
    });
  });

  group('VO2 norms', () {
    test('anchors', () {
      expect(vo2Percentile(vo2: 45.4, age: 25, sex: BiologicalSex.male), closeTo(60, 1e-9));
      expect(vo2Percentile(vo2: 42.4, age: 31, sex: BiologicalSex.female), closeTo(80, 1e-9));
      expect(vo2Percentile(vo2: 54.0, age: 35, sex: BiologicalSex.male), closeTo(95, 1e-9));
    });
    test('interpolates, extrapolates, clamps and inverts', () {
      expect(vo2Percentile(vo2: 48.25, age: 25, sex: BiologicalSex.male), closeTo(70, 1e-9));
      expect(vo2Percentile(vo2: 30, age: 25, sex: BiologicalSex.male), lessThan(20));
      expect(vo2Percentile(vo2: 10, age: 25, sex: BiologicalSex.male), 1);
      expect(vo2Percentile(vo2: 90, age: 25, sex: BiologicalSex.male), 99.9);
      expect(vo2AtPercentile(percentile: 70, age: 25, sex: BiologicalSex.male), closeTo(48.25, 1e-9));
      expect(vo2Percentile(vo2: 40, age: 18, sex: BiologicalSex.male), vo2Percentile(vo2: 40, age: 25, sex: BiologicalSex.male));
    });
    test('higher fitness never lowers percentile', () {
      var last = 0.0;
      for (var v = 15.0; v < 80; v += 0.5) {
        final p = vo2Percentile(vo2: v, age: 40, sex: BiologicalSex.female);
        expect(p, greaterThanOrEqualTo(last));
        last = p;
      }
    });
  });

  group('starting level', () {
    test('detrained restart is level 1', () {
      final l = startingLevel(
        run: RunAbility.none, recency: CardioRecency.overSix, smoking: Smoking.quitRecently,
        vo2Percentile: 10, restingHr: 78, weeklyMinutes: 0,
      );
      expect(l.level, 1);
      expect(l.points, 1);
    });
    test('intermediate runner', () {
      final l = startingLevel(
        run: RunAbility.thirtyPlus, recency: CardioRecency.current, smoking: Smoking.never,
        vo2Percentile: 70, restingHr: 58, weeklyMinutes: 200,
      );
      expect(l.level, greaterThanOrEqualTo(8));
    });
    test('run ability caps the level', () {
      final l = startingLevel(
        run: RunAbility.none, recency: CardioRecency.current, smoking: Smoking.never,
        vo2Percentile: 95, restingHr: 48, weeklyMinutes: 400,
      );
      expect(l.level, 2);
    });
    test('missing Health data is neutral, not penalised', () {
      final l = startingLevel(run: RunAbility.fifteenTo30, recency: CardioRecency.current, smoking: Smoking.never);
      expect(l.maxPoints, 15);
      expect(l.level, 1 + (9 * 12 / 15).floor());
    });
    test('level always in 1..10', () {
      for (final r in RunAbility.values) {
        for (final c in CardioRecency.values) {
          for (final s in Smoking.values) {
            final l = startingLevel(run: r, recency: c, smoking: s, vo2Percentile: 50, restingHr: 60, weeklyMinutes: 100);
            expect(l.level, inInclusiveRange(1, 10));
          }
        }
      }
    });
  });
}
