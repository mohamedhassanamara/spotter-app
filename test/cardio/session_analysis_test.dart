import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/domain/max_hr.dart';
import 'package:spotter/features/cardio/domain/session_analysis.dart';
import 'package:spotter/features/cardio/domain/zones.dart';

void main() {
  // Resting 60, max 190: Z1 125–138, Z2 138–151, Z3 151–164, Z4 164–177, Z5 177–190.
  final zones = HrZones.compute(restingHr: 60, maxHr: 190);
  final start = DateTime(2026, 11, 9, 7);
  List<HrSample> flat(double bpm, int seconds, {int from = 0}) => [for (var s = from; s < from + seconds; s += 5) HrSample(start.add(Duration(seconds: s)), bpm)];

  test('time in zone, main zone and its share, average and max, load (simplified TRIMP)', () {
    final samples = [...flat(145, 1200), ...flat(158, 600, from: 1200)];
    final a = analyzeSession(samples: samples, zones: zones, start: start, end: start.add(const Duration(minutes: 30)));
    expect(a.zoneSeconds[2], closeTo(1200, 5));
    expect(a.zoneSeconds[3], closeTo(600, 5));
    expect(a.mainZone, 2);
    expect(a.mainZonePct, closeTo(66.7, 0.5));
    expect(a.avgHr, closeTo(149.3, 0.5));
    expect(a.maxHr, 158);
    expect(a.load, closeTo(20 * 2 + 10 * 3, 0.5));
    expect(a.easyPct, closeTo(66.7, 0.5));
    expect(a.durationSec, 1800);
  });

  test('no heart rate: nothing is invented', () {
    final a = analyzeSession(samples: const [], zones: zones, start: start, end: start.add(const Duration(minutes: 20)));
    expect(a.hasHeartRate, isFalse);
    expect(a.avgHr, isNull);
    expect(a.load, isNull);
    expect(a.mainZone, isNull);
    expect(a.minutes, 20);
  });

  test('a hole in the record is not counted as time at the last heart rate', () {
    final samples = [...flat(145, 300), ...flat(145, 300, from: 3000)];
    final a = analyzeSession(samples: samples, zones: zones, start: start, end: start.add(const Duration(minutes: 60)));
    expect(a.zoneSeconds[2], lessThan(700));
  });

  group('heart-rate drift on steady sessions', () {
    test('steady 40 min with the second half 6 % higher: drift ≈ 6 %', () {
      final samples = [...flat(140, 1200, from: 0), ...flat(148.4, 1200, from: 1200)];
      final a = analyzeSession(samples: samples, zones: zones, start: start, end: start.add(const Duration(minutes: 40)));
      expect(a.hrDriftPct, isNotNull);
      expect(a.hrDriftPct!, closeTo(6, 1.2));
    });

    test('intervals are not steady: no drift', () {
      final samples = [for (var i = 0; i < 8; i++) ...flat(i.isEven ? 170 : 120, 300, from: i * 300)];
      final a = analyzeSession(samples: samples, zones: zones, start: start, end: start.add(const Duration(minutes: 40)));
      expect(a.hrDriftPct, isNull);
    });

    test('under 20 minutes: no drift', () {
      final a = analyzeSession(samples: flat(140, 900), zones: zones, start: start, end: start.add(const Duration(minutes: 15)));
      expect(a.hrDriftPct, isNull);
    });
  });

  test('one-minute recovery from the samples after the end', () {
    final end = start.add(const Duration(minutes: 30));
    final samples = [...flat(150, 1800), HrSample(end.add(const Duration(seconds: 60)), 120)];
    expect(hrRecoveryFromSamples(samples, end), closeTo(30, 0.5));
    expect(hrRecoveryFromSamples(flat(150, 1800), end), isNull);
  });

  test('combining heart-rate lists keeps one sample per timestamp, the first list wins', () {
    final t = start;
    final merged = combineHeartRate([[HrSample(t, 100)], [HrSample(t, 999), HrSample(t.add(const Duration(seconds: 5)), 110)]]);
    expect(merged.map((s) => s.bpm), [100, 110]);
  });
}
