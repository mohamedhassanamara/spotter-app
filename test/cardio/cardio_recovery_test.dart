import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/domain/history.dart';
import 'package:spotter/core/domain/muscles.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/recovery/domain/recovery.dart';

final _now = DateTime(2026, 11, 9, 18);
TrainingHistory _empty() => TrainingHistory(const []);

CardioFatigueInput _c(CardioModality m, Map<int, double> zones, {int sprints = 0, int hoursAgo = 2}) =>
    CardioFatigueInput(at: _now.subtract(Duration(hours: hoursAgo)), modality: m, zoneMinutes: zones, sprints: sprints);

void main() {
  test('cardio adds fatigue to the legs only, scaled by zone and duration', () {
    final r = computeRecovery(_empty(), now: _now, cardio: [_c(CardioModality.treadmill, {2: 45})]);
    expect(r.of(Muscle.quadriceps).fatigue, greaterThan(1.5));
    expect(r.of(Muscle.calves).fatigue, greaterThan(1.5));
    expect(r.of(Muscle.biceps).fatigue, 0);
    expect(r.of(Muscle.lats).fatigue, 0);
    final longer = computeRecovery(_empty(), now: _now, cardio: [_c(CardioModality.treadmill, {2: 90})]);
    expect(longer.of(Muscle.quadriceps).fatigue, greaterThan(r.of(Muscle.quadriceps).fatigue));
    final harder = computeRecovery(_empty(), now: _now, cardio: [_c(CardioModality.treadmill, {4: 45})]);
    expect(harder.of(Muscle.quadriceps).fatigue, greaterThan(r.of(Muscle.quadriceps).fatigue));
  });

  test('each machine loads different muscles: running calves, bike mostly quads, stairs glutes and quads, elliptical lighter', () {
    double f(CardioModality m, Muscle x) => computeRecovery(_empty(), now: _now, cardio: [_c(m, {2: 40})]).of(x).fatigue;
    expect(f(CardioModality.outdoorRun, Muscle.calves), greaterThan(f(CardioModality.bike, Muscle.calves) * 3));
    expect(f(CardioModality.bike, Muscle.quadriceps), greaterThan(f(CardioModality.bike, Muscle.glutes) * 2));
    expect(f(CardioModality.stairMachine, Muscle.glutes), greaterThanOrEqualTo(f(CardioModality.stairMachine, Muscle.quadriceps)));
    expect(f(CardioModality.elliptical, Muscle.quadriceps), lessThan(f(CardioModality.outdoorRun, Muscle.quadriceps)));
  });

  test('sprints cost heavy leg fatigue: 8 sprints load the quads more than 20 easy minutes', () {
    final sprints = computeRecovery(_empty(), now: _now, cardio: [_c(CardioModality.bike, {1: 15, 5: 2}, sprints: 8)]);
    final easy = computeRecovery(_empty(), now: _now, cardio: [_c(CardioModality.bike, {2: 20})]);
    expect(sprints.of(Muscle.quadriceps).fatigue, greaterThan(easy.of(Muscle.quadriceps).fatigue * 3));
  });

  test('cardio fatigue decays like sets: gone after a few days', () {
    final fresh = computeRecovery(_empty(), now: _now, cardio: [_c(CardioModality.treadmill, {3: 40})]);
    final later = computeRecovery(_empty(), now: _now.add(const Duration(days: 4)), cardio: [_c(CardioModality.treadmill, {3: 40})]);
    expect(later.of(Muscle.quadriceps).fatigue, lessThan(fresh.of(Muscle.quadriceps).fatigue / 3));
  });

  test('a long hard run makes the legs not ready; the last-session label names the cardio', () {
    final r = computeRecovery(_empty(), now: _now, cardio: [_c(CardioModality.outdoorRun, {3: 40, 4: 20}, hoursAgo: 1)]);
    expect(r.of(Muscle.quadriceps).band, isNot(RecoveryBand.ready));
    expect(r.of(Muscle.quadriceps).lastSession, 'Cardio');
  });

  test('no cardio: the lifting-only result is unchanged', () {
    final a = computeRecovery(_empty(), now: _now), b = computeRecovery(_empty(), now: _now, cardio: const []);
    for (final m in Muscle.values) {
      expect(a.of(m).fatigue, b.of(m).fatigue);
    }
  });
}
