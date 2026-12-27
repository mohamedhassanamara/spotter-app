import 'dart:math' as math;

import 'cardio_config.dart';
import 'max_hr.dart';
import 'zones.dart';

/// What the heart-rate record of one imported session says. Analysis only: nothing here decides what to do next.
class SessionAnalysis {
  const SessionAnalysis({
    required this.durationSec,
    required this.zoneSeconds,
    required this.mainZone,
    required this.mainZonePct,
    required this.avgHr,
    required this.maxHr,
    required this.hrDriftPct,
    required this.hrRecovery1m,
    required this.load,
  });

  final int durationSec;

  /// Seconds per zone (1–5); empty without heart rate. Heart rate below Zone 1 counts as Zone 1.
  final Map<int, double> zoneSeconds;

  /// The zone with the most time, and its share (0–100) of the time with heart rate. Null without heart rate.
  final int? mainZone;
  final double? mainZonePct;
  final double? avgHr;
  final double? maxHr;

  /// Steady sessions only: heart-rate rise (%) from the first to the second half at the same effort.
  final double? hrDriftPct;

  /// Beats dropped in the first minute after stopping.
  final double? hrRecovery1m;

  /// Simplified TRIMP: Σ minutes in zone × zone number. Null without heart rate.
  final double? load;

  bool get hasHeartRate => zoneSeconds.isNotEmpty;
  double get minutes => durationSec / 60;

  /// Seconds in Zone 1 and 2 together are "easy"; this is their share of the time with heart rate (0–100), null without heart rate.
  double? get easyPct {
    final total = zoneSeconds.values.fold<double>(0, (a, b) => a + b);
    if (total <= 0) return null;
    return ((zoneSeconds[1] ?? 0) + (zoneSeconds[2] ?? 0)) / total * 100;
  }
}

/// Zone time, average and max heart rate, drift and load for a session from its heart-rate [samples] (empty when Health has none).
/// [end] is the end of the workout; [hrRecovery1m] comes from the samples after it (see [hrRecoveryFromSamples]).
SessionAnalysis analyzeSession({
  required List<HrSample> samples,
  required HrZones zones,
  required DateTime start,
  required DateTime end,
  double? hrRecovery1m,
}) {
  final durationSec = math.max(0, end.difference(start).inSeconds);
  final sorted = [for (final s in samples) if (!s.at.isBefore(start) && !s.at.isAfter(end)) s]..sort((a, b) => a.at.compareTo(b.at));
  if (sorted.isEmpty) {
    return SessionAnalysis(durationSec: durationSec, zoneSeconds: const {}, mainZone: null, mainZonePct: null, avgHr: null, maxHr: null, hrDriftPct: null, hrRecovery1m: hrRecovery1m, load: null);
  }

  final zoneSec = <int, double>{};
  var weighted = 0.0, total = 0.0;
  for (var i = 0; i < sorted.length; i++) {
    final cur = sorted[i];
    final nextAt = i + 1 < sorted.length ? sorted[i + 1].at : cur.at.add(const Duration(seconds: 5));
    // A gap longer than a minute is a hole in the record, not time at that heart rate.
    final dt = math.min(60.0, nextAt.difference(cur.at).inMilliseconds / 1000.0);
    if (dt <= 0) continue;
    final z = zones.zoneOf(cur.bpm)?.number ?? (cur.bpm >= zones.zone(5).high ? 5 : 1);
    zoneSec[z] = (zoneSec[z] ?? 0) + dt;
    weighted += cur.bpm * dt;
    total += dt;
  }
  if (total == 0) {
    return SessionAnalysis(durationSec: durationSec, zoneSeconds: const {}, mainZone: null, mainZonePct: null, avgHr: null, maxHr: null, hrDriftPct: null, hrRecovery1m: hrRecovery1m, load: null);
  }

  var main = 1;
  for (final e in zoneSec.entries) {
    if (e.value > (zoneSec[main] ?? 0)) main = e.key;
  }
  final load = zoneSec.entries.fold<double>(0, (a, e) => a + e.value / 60 * (CardioConfig.zoneWeight[e.key] ?? 0));

  return SessionAnalysis(
    durationSec: durationSec,
    zoneSeconds: zoneSec,
    mainZone: main,
    mainZonePct: (zoneSec[main] ?? 0) / total * 100,
    avgHr: weighted / total,
    maxHr: sustainedPeak(sorted) ?? sorted.map((s) => s.bpm).reduce(math.max),
    hrDriftPct: _drift(sorted, start, durationSec),
    hrRecovery1m: hrRecovery1m,
    load: load,
  );
}

/// Heart-rate drift of a steady session: the second half against the first, both after the first [CardioConfig.driftSettleSeconds] of
/// settling. Steady = at least [CardioConfig.steadyMinSeconds] long and the coefficient of variation of the heart rate after the settling
/// minutes at most [CardioConfig.steadyMaxVariation] (intervals and stop-start sessions are not steady). Null otherwise.
double? _drift(List<HrSample> sorted, DateTime start, int durationSec) {
  if (durationSec < CardioConfig.steadyMinSeconds) return null;
  final settled = [for (final s in sorted) if (s.at.difference(start).inSeconds >= CardioConfig.driftSettleSeconds) s];
  if (settled.length < 10) return null;
  final mean = settled.fold<double>(0, (a, s) => a + s.bpm) / settled.length;
  final variance = settled.fold<double>(0, (a, s) => a + math.pow(s.bpm - mean, 2)) / settled.length;
  if (mean <= 0 || math.sqrt(variance) / mean > CardioConfig.steadyMaxVariation) return null;
  final mid = (CardioConfig.driftSettleSeconds + durationSec) / 2;
  double? avg(Iterable<HrSample> v) {
    final l = v.map((s) => s.bpm).toList();
    return l.isEmpty ? null : l.reduce((a, b) => a + b) / l.length;
  }

  final first = avg(settled.where((s) => s.at.difference(start).inSeconds < mid));
  final second = avg(settled.where((s) => s.at.difference(start).inSeconds >= mid));
  if (first == null || second == null || first <= 0) return null;
  return (second - first) / first * 100;
}

/// Merges heart-rate sample lists into one, oldest first, one per timestamp (the first list wins on a clash): the workout's own record and
/// Health's samples of the same window.
List<HrSample> combineHeartRate(Iterable<List<HrSample>> lists) {
  final byTime = <int, HrSample>{};
  for (final l in lists) {
    for (final s in l) {
      byTime.putIfAbsent(s.at.millisecondsSinceEpoch, () => s);
    }
  }
  return byTime.values.toList()..sort((a, b) => a.at.compareTo(b.at));
}

/// One-minute heart-rate recovery from samples around the end of the session: the average of the
/// last 10 s before [end] minus the sample nearest [end] + 60 s (within ±15 s). Null when unavailable.
double? hrRecoveryFromSamples(List<HrSample> samples, DateTime end) {
  final before = [for (final s in samples) if (!s.at.isAfter(end) && end.difference(s.at).inSeconds <= 10) s.bpm];
  if (before.isEmpty) return null;
  final target = end.add(const Duration(seconds: 60));
  HrSample? near;
  for (final s in samples) {
    final d = s.at.difference(target).inSeconds.abs();
    if (d <= 15 && (near == null || d < near.at.difference(target).inSeconds.abs())) near = s;
  }
  if (near == null) return null;
  return before.reduce((a, b) => a + b) / before.length - near.bpm;
}
