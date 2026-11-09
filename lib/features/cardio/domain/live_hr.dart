import 'dart:math' as math;

import 'max_hr.dart';

/// One heart-rate sample as the phone got it: when it was measured ([at], the sample's own timestamp from Health) and when it reached the
/// app ([arrivedAt]). The difference is the real Health-sync delay.
class HrReading {
  const HrReading({required this.at, required this.arrivedAt, required this.bpm});
  final DateTime at;
  final DateTime arrivedAt;
  final double bpm;

  Duration get delay {
    final d = arrivedAt.difference(at);
    return d.isNegative ? Duration.zero : d;
  }
}

/// Min / median / max of the sync delay over a session.
class HrDelayStats {
  const HrDelayStats({required this.count, required this.min, required this.median, required this.max});
  final int count;
  final Duration min;
  final Duration median;
  final Duration max;

  Map<String, Object> toJson() => {'count': count, 'minMs': min.inMilliseconds, 'medianMs': median.inMilliseconds, 'maxMs': max.inMilliseconds};

  @override
  String toString() => 'HR sync delay over $count samples: min ${min.inMilliseconds / 1000} s, median ${median.inMilliseconds / 1000} s, max ${max.inMilliseconds / 1000} s';
}

/// The live heart rate of a session, from Apple Health only: the samples the Watch's Workout app writes. Duplicates (the same timestamp
/// delivered twice by the query) are dropped; the reading is "stale" when the newest sample is older than [staleAfter], and then the
/// screen greys it out and goes by feel and the timer.
class LiveHrTracker {
  LiveHrTracker({this.staleAfter = const Duration(seconds: 20), this.noSamplesAfter = const Duration(seconds: 60)});

  final Duration staleAfter;

  /// With no sample at all this long into the session, the screen hints to start a workout on the Watch.
  final Duration noSamplesAfter;

  final _byTime = <int, HrReading>{};

  /// All readings, oldest first (by sample time).
  List<HrReading> get readings => [..._byTime.values]..sort((a, b) => a.at.compareTo(b.at));

  int get count => _byTime.length;

  /// Adds a reading; false when a sample with that timestamp is already known.
  bool add(HrReading r) {
    final key = r.at.millisecondsSinceEpoch;
    if (_byTime.containsKey(key)) return false;
    _byTime[key] = r;
    return true;
  }

  /// The newest reading (by sample time).
  HrReading? get latest {
    HrReading? best;
    for (final r in _byTime.values) {
      if (best == null || r.at.isAfter(best.at)) best = r;
    }
    return best;
  }

  /// How old the newest reading is at [now] (null without any).
  Duration? age(DateTime now) {
    final l = latest;
    if (l == null) return null;
    final d = now.difference(l.at);
    return d.isNegative ? Duration.zero : d;
  }

  /// No reading, or the newest is older than [staleAfter].
  bool isStale(DateTime now) {
    final a = age(now);
    return a == null || a > staleAfter;
  }

  /// The number to show and to coach with: null when stale.
  double? currentBpm(DateTime now) => isStale(now) ? null : latest!.bpm;

  /// Nothing has arrived since the session began, and a minute has passed: the Watch is probably not in a workout.
  bool showNoWorkoutHint(DateTime sessionStart, DateTime now) => _byTime.isEmpty && now.difference(sessionStart) >= noSamplesAfter;

  HrDelayStats? delayStats() {
    if (_byTime.isEmpty) return null;
    final ds = [for (final r in _byTime.values) r.delay]..sort();
    final mid = ds.length ~/ 2;
    final median = ds.length.isOdd ? ds[mid] : Duration(microseconds: (ds[mid - 1].inMicroseconds + ds[mid].inMicroseconds) ~/ 2);
    return HrDelayStats(count: ds.length, min: ds.first, median: median, max: ds.last);
  }

  List<HrSample> toSamples() => [for (final r in readings) HrSample(r.at, r.bpm)];
}

/// Merges heart-rate sample lists into one, oldest first, one per timestamp (the first list wins on a clash): the complete data of the
/// matched Apple Workout, Health's samples of the window and the readings seen live.
List<HrSample> combineHeartRate(Iterable<List<HrSample>> lists) {
  final byTime = <int, HrSample>{};
  for (final l in lists) {
    for (final s in l) {
      byTime.putIfAbsent(s.at.millisecondsSinceEpoch, () => s);
    }
  }
  return byTime.values.toList()..sort((a, b) => a.at.compareTo(b.at));
}

/// Average of the readings (null when none).
double? averageBpm(List<HrReading> readings) => readings.isEmpty ? null : readings.map((r) => r.bpm).reduce((a, b) => a + b) / readings.length;

double clampBpm(double v, double lo, double hi) => math.max(lo, math.min(hi, v));
