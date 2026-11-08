import 'dart:math' as math;

import 'max_hr.dart';
import 'plan_config.dart';
import 'plan_models.dart';
import 'zones.dart';

/// How the user rated a finished session.
enum SessionRating {
  easy('Easy'),
  justRight('Just right'),
  hard('Hard'),
  couldntFinish('Couldn\'t finish');

  const SessionRating(this.label);
  final String label;

  /// The face on the rating buttons, in plan history and in session details.
  String get emoji => switch (this) {
        SessionRating.easy => '😌',
        SessionRating.justRight => '🙂',
        SessionRating.hard => '😮‍💨',
        SessionRating.couldntFinish => '😵',
      };

  static SessionRating? fromName(String? n) {
    for (final r in values) {
      if (r.name == n) return r;
    }
    return null;
  }
}

class SessionResult {
  const SessionResult({
    required this.completionPct,
    required this.timeInZonePct,
    required this.aboveZonePct,
    required this.avgHr,
    required this.maxHr,
    required this.hrDriftPct,
    required this.hrRecovery1m,
    required this.load,
    required this.zoneSeconds,
  });

  /// 0–100: how much of the planned time was done.
  final double completionPct;

  /// 0–100: of the time in steps that have a target zone, the share spent in it. Null when HR is unavailable or the
  /// session is guided by effort (sprints).
  final double? timeInZonePct;

  /// 0–100: the share of target-zone time spent above the zone.
  final double? aboveZonePct;
  final double? avgHr;
  final double? maxHr;

  /// Steady sessions: HR rise (%) between the first and second half of the steady block at the same effort.
  final double? hrDriftPct;

  /// Beats dropped in the first minute after stopping.
  final double? hrRecovery1m;

  /// Σ minutes in the zone actually reached × zone weight (the planned load × completion without HR).
  final double load;
  final Map<int, double> zoneSeconds;
}

/// Seconds in each planned step's window, from the session start.
List<({SessionStep step, double from, double to})> stepTimeline(PlannedSession s) {
  final out = <({SessionStep step, double from, double to})>[];
  var t = 0.0;
  for (final st in s.steps) {
    out.add((step: st, from: t, to: t + st.seconds));
    t += st.seconds;
  }
  return out;
}

/// Is [bpm] in the target of [step]? Zone 1 steps (warm-up, walks, recovery) are satisfied by being at
/// or below Zone 1's top; a Zone 2 target accepts Zone 3 early on the ladder (steps 1–4); harder
/// targets are met by reaching the zone's lower bound.
bool inTarget(double bpm, SessionStep step, HrZones zones, {int? ladderStep}) {
  final z = step.zone;
  if (z <= 1) return bpm < zones.zone(2).low;
  if (z == 2) {
    final top = (ladderStep != null && ladderStep <= 4) ? zones.zone(3).high : zones.zone(2).high;
    return bpm >= zones.zone(2).low && bpm < top;
  }
  return bpm >= zones.zone(z).low;
}

bool aboveTarget(double bpm, SessionStep step, HrZones zones, {int? ladderStep}) {
  final z = step.zone;
  if (z >= 3) return false;
  if (z <= 1) return bpm >= zones.zone(2).high;
  final top = (ladderStep != null && ladderStep <= 4) ? zones.zone(3).high : zones.zone(2).high;
  return bpm >= top;
}

/// Computes the results of a session from its heart-rate samples (empty when unavailable).
/// [elapsedSeconds] is the time actually spent; [samples] are timestamped; [start] is the session start.
SessionResult computeResult({
  required PlannedSession session,
  required HrZones zones,
  required List<HrSample> samples,
  required DateTime start,
  required double elapsedSeconds,
  double? hrRecovery1m,
}) {
  final planned = session.seconds.toDouble();
  final completion = planned == 0 ? 0.0 : (elapsedSeconds / planned * 100).clamp(0.0, 100.0);
  final sorted = [...samples]..sort((a, b) => a.at.compareTo(b.at));
  final tl = stepTimeline(session);

  if (sorted.isEmpty) {
    return SessionResult(
      completionPct: completion,
      timeInZonePct: null,
      aboveZonePct: null,
      avgHr: null,
      maxHr: null,
      hrDriftPct: null,
      hrRecovery1m: hrRecovery1m,
      load: session.load * completion / 100,
      zoneSeconds: const {},
    );
  }

  final zoneSec = <int, double>{};
  var targetSec = 0.0, inSec = 0.0, aboveSec = 0.0;
  var weighted = 0.0, total = 0.0;
  for (var i = 0; i < sorted.length; i++) {
    final cur = sorted[i];
    final nextAt = i + 1 < sorted.length ? sorted[i + 1].at : cur.at.add(const Duration(seconds: 5));
    final dt = math.min(60.0, nextAt.difference(cur.at).inMilliseconds / 1000.0);
    if (dt <= 0) continue;
    final off = cur.at.difference(start).inMilliseconds / 1000.0;
    final z = zones.zoneOf(cur.bpm)?.number ?? 1;
    zoneSec[z] = (zoneSec[z] ?? 0) + dt;
    weighted += cur.bpm * dt;
    total += dt;
    final step = tl.where((x) => off >= x.from && off < x.to).map((x) => x.step).firstOrNull;
    if (step != null && !step.byEffort) {
      targetSec += dt;
      if (inTarget(cur.bpm, step, zones, ladderStep: session.ladderStep)) inSec += dt;
      if (aboveTarget(cur.bpm, step, zones, ladderStep: session.ladderStep)) aboveSec += dt;
    }
  }

  // Load from the zones actually reached.
  final load = zoneSec.entries.fold(0.0, (a, e) => a + e.value / 60 * PlanConfig.zoneWeight[e.key]!);

  // Drift: second half vs first half of the main steady block (needs ≥ 20 min).
  double? drift;
  final steady = tl.where((x) => x.step.kind == StepKind.steady).toList();
  if (steady.length == 1 && steady.first.to - steady.first.from >= 20 * 60) {
    final b = steady.first;
    final mid = (b.from + b.to) / 2;
    double avg(double a, double z) {
      final v = [for (final s in sorted) if (s.at.difference(start).inSeconds >= a && s.at.difference(start).inSeconds < z) s.bpm];
      return v.isEmpty ? double.nan : v.reduce((x, y) => x + y) / v.length;
    }

    // Skip the first 5 minutes of the block: heart rate is still settling.
    final first = avg(b.from + 300, mid), second = avg(mid, b.to);
    if (!first.isNaN && !second.isNaN && first > 0) drift = (second - first) / first * 100;
  }

  return SessionResult(
    completionPct: completion,
    timeInZonePct: targetSec == 0 ? null : inSec / targetSec * 100,
    aboveZonePct: targetSec == 0 ? null : aboveSec / targetSec * 100,
    avgHr: total == 0 ? null : weighted / total,
    maxHr: sustainedPeak(sorted) ?? sorted.map((s) => s.bpm).reduce(math.max),
    hrDriftPct: drift,
    hrRecovery1m: hrRecovery1m,
    load: load,
    zoneSeconds: zoneSec,
  );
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
