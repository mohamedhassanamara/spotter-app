import 'dart:math' as math;

import 'cardio_config.dart';

enum MaxHrSource { manual, workouts, tanaka }

class MaxHrEstimate {
  const MaxHrEstimate(this.bpm, this.source, this.note);
  final int bpm;
  final MaxHrSource source;
  final String note;

  String get sourceLabel => switch (source) {
        MaxHrSource.manual => 'Set by you',
        MaxHrSource.workouts => 'Your workouts',
        MaxHrSource.tanaka => 'Age estimate (208 − 0.7 × age)',
      };
}

class HrSample {
  const HrSample(this.at, this.bpm);
  final DateTime at;
  final double bpm;
}

/// Heart-rate samples of one workout.
class WorkoutHr {
  const WorkoutHr(this.start, this.samples);
  final DateTime start;
  final List<HrSample> samples;
}

int tanakaMaxHr(int age) => (CardioConfig.tanakaBase - CardioConfig.tanakaSlope * age).round();

/// Highest *sustained* HR in [samples]: the maximum over every run of
/// [CardioConfig.sustainSamples] consecutive samples (gaps ≤ the limit) of the run's minimum.
/// Implausible samples break a run. Null when there is no such run.
double? sustainedPeak(List<HrSample> samples) {
  final s = [...samples]..sort((a, b) => a.at.compareTo(b.at));
  final n = CardioConfig.sustainSamples;
  double? best;
  var run = <double>[];
  DateTime? prev;
  for (final x in s) {
    final ok = x.bpm >= CardioConfig.plausibleMinHr && x.bpm <= CardioConfig.plausibleMaxHr;
    final gapOk = prev == null || x.at.difference(prev).inSeconds <= CardioConfig.sustainMaxGapSeconds;
    if (!ok || !gapOk) run = [];
    prev = x.at;
    if (!ok) continue;
    run.add(x.bpm);
    if (run.length > n) run.removeAt(0);
    if (run.length == n) {
      final m = run.reduce(math.min);
      if (best == null || m > best) best = m;
    }
  }
  return best;
}

/// The max HR to use: manual override > observed in the last 6 months > Tanaka.
MaxHrEstimate estimateMaxHr({
  required int? age,
  required List<WorkoutHr> workouts,
  required DateTime now,
  int? manual,
}) {
  if (manual != null) return MaxHrEstimate(manual, MaxHrSource.manual, 'Edited by you.');
  final tanaka = tanakaMaxHr(age ?? 35);
  final since = now.subtract(const Duration(days: CardioConfig.maxHrWindowDays));
  final peaks = <double>[];
  for (final w in workouts) {
    if (w.start.isBefore(since)) continue;
    final p = sustainedPeak(w.samples);
    if (p != null) peaks.add(p);
  }
  if (peaks.length < CardioConfig.minWorkoutsForObserved) {
    return MaxHrEstimate(tanaka, MaxHrSource.tanaka, 'Not enough workouts with heart-rate data yet.');
  }
  final observed = peaks.reduce(math.max);
  if (observed < tanaka * CardioConfig.minObservedFractionOfTanaka) {
    return MaxHrEstimate(tanaka, MaxHrSource.tanaka, 'Your workouts have not come close to a max effort yet.');
  }
  final capped = math.min(observed, tanaka + CardioConfig.maxAboveTanaka);
  return MaxHrEstimate(capped.round(), MaxHrSource.workouts, 'Highest sustained HR in the last 6 months.');
}
