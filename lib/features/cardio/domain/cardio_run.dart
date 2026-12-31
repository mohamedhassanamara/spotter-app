import 'dart:math' as math;

import 'max_hr.dart';
import 'modality.dart';
import 'plan_config.dart';
import 'plan_models.dart';
import 'session_analysis.dart';
import 'session_text.dart';
import 'zones.dart';

/// A cardio session while it runs, exactly as the phone and the watch store it and send it to each other (Core/CardioRun.swift and
/// core/CardioRun.kt are its twins; docs/WATCH.md).
///
/// It holds no "current step": where the session is follows from the clock, the pauses and the skips. So the phone and the watch show the
/// same second without talking to each other, and a lost message can never leave one of them behind.
class CardioRun {
  const CardioRun({
    required this.id,
    this.key,
    required this.title,
    required this.activity,
    required this.indoor,
    required this.steps,
    required this.startedAt,
    this.pausedAt,
    this.pausedMs = 0,
    this.skipped = 0,
    this.option,
    this.machine,
    this.zones = const [],
  });

  /// `c-…`, given by whoever started it.
  final String id;

  /// The planned session it is ("w2-d3"); null for a session outside the plan.
  final String? key;
  final String title;

  /// running | cycling | elliptical | stairs: the workout type in Health.
  final String activity;
  final bool indoor;
  final List<RunStep> steps;
  final DateTime startedAt;

  /// Since when it is paused.
  final DateTime? pausedAt;
  final int pausedMs;

  /// Seconds of the plan that were skipped.
  final int skipped;

  /// The intensity option and the machine ([CardioModality] name).
  final String? option, machine;

  /// Where the zones 1–5 begin on this machine, in bpm.
  final List<int> zones;

  static bool isId(String? s) => s != null && s.startsWith('c-');

  bool get isPaused => pausedAt != null;
  int get totalSeconds => steps.fold(0, (a, s) => a + s.seconds);

  /// Seconds moved so far, pauses left out.
  int activeSeconds(DateTime now) {
    final end = pausedAt ?? now;
    return math.max(0, (end.millisecondsSinceEpoch - startedAt.millisecondsSinceEpoch - pausedMs) ~/ 1000);
  }

  /// How far into the plan: the time moved plus what was skipped.
  int planSeconds(DateTime now) => activeSeconds(now) + skipped;

  RunPosition at(DateTime now) => positionAt(planSeconds(now));

  RunPosition positionAt(int t) {
    var start = 0;
    for (final (i, s) in steps.indexed) {
      if (t < start + s.seconds) return RunPosition(index: i, step: s, secondsIn: t - start, secondsLeft: start + s.seconds - t, next: i + 1 < steps.length ? steps[i + 1] : null);
      start += s.seconds;
    }
    return RunPosition(index: steps.length - 1, step: steps.last, secondsIn: steps.last.seconds, secondsLeft: 0, over: t - start);
  }

  /// Which round of the intervals step [index] belongs to, its recovery included: "round 5 of 6", the fifth hill of the picture. Null outside them.
  ({int round, int of})? roundAt(int index) {
    final work = [for (final (i, s) in steps.indexed) if (s.kind == StepKind.work) i];
    if (work.length < 2 || index < work.first) return null;
    if (steps[index].kind != StepKind.work && steps[index].kind != StepKind.recovery) return null;
    return (round: work.where((i) => i <= index).length, of: work.length);
  }

  /// 0–100: how much of the plan was really done. Skipped time does not count.
  double completionPct(DateTime end) => totalSeconds == 0 ? 0 : math.min(100, activeSeconds(end) / totalSeconds * 100);

  CardioRun pause(DateTime at) => isPaused ? this : _copy(pausedAt: () => at.isBefore(startedAt) ? startedAt : at);
  CardioRun resume(DateTime at) => !isPaused ? this : _copy(pausedAt: () => null, pausedMs: pausedMs + math.max(0, at.difference(pausedAt!).inMilliseconds));
  CardioRun skip(int seconds) => _copy(skipped: skipped + math.max(0, seconds));

  CardioRun _copy({DateTime? Function()? pausedAt, int? pausedMs, int? skipped}) => CardioRun(
        id: id,
        key: key,
        title: title,
        activity: activity,
        indoor: indoor,
        steps: steps,
        startedAt: startedAt,
        pausedAt: pausedAt == null ? this.pausedAt : pausedAt(),
        pausedMs: pausedMs ?? this.pausedMs,
        skipped: skipped ?? this.skipped,
        option: option,
        machine: machine,
        zones: zones,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'key': ?key,
        'title': title,
        'activity': activity,
        'indoor': indoor,
        'steps': [for (final s in steps) s.toJson()],
        'startedAt': startedAt.millisecondsSinceEpoch,
        'pausedAt': ?pausedAt?.millisecondsSinceEpoch,
        'pausedMs': pausedMs,
        'skipped': skipped,
        'option': ?option,
        'machine': ?machine,
        'zones': zones,
      };

  static CardioRun? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final m = raw.cast<String, Object?>();
    final id = m['id'], start = m['startedAt'], steps = [for (final s in (m['steps'] as List<Object?>? ?? const [])) ?RunStep.fromJson(s)];
    if (id is! String || !isId(id) || start is! num || steps.isEmpty) return null;
    DateTime time(num ms) => DateTime.fromMillisecondsSinceEpoch(ms.round());
    return CardioRun(
      id: id,
      key: m['key'] as String?,
      title: m['title'] as String? ?? 'Cardio',
      activity: m['activity'] as String? ?? 'running',
      indoor: m['indoor'] != false,
      steps: steps,
      startedAt: time(start),
      pausedAt: m['pausedAt'] is num ? time(m['pausedAt']! as num) : null,
      pausedMs: (m['pausedMs'] as num?)?.round() ?? 0,
      skipped: (m['skipped'] as num?)?.round() ?? 0,
      option: m['option'] as String?,
      machine: m['machine'] as String?,
      zones: [for (final z in (m['zones'] as List<Object?>? ?? const [])) if (z is num) z.round()],
    );
  }
}

/// One timed step with its heart-rate range.
class RunStep {
  const RunStep({required this.kind, required this.seconds, required this.zone, required this.name, this.low, this.high});
  final StepKind kind;
  final int seconds;
  final int zone;
  final String name;

  /// The range in bpm; both null when the step goes by effort (sprints).
  final int? low, high;

  bool get byEffort => low == null || high == null;

  /// Only the parts that are the work of the session are judged for being too low: nobody has to be "in the zone" while warming up.
  bool get isWork => kind == StepKind.work || kind == StepKind.steady;

  Map<String, Object?> toJson() => {'k': kind.name, 's': seconds, 'z': zone, 'n': name, 'lo': ?low, 'hi': ?high};

  static RunStep? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final s = raw['s'];
    if (s is! num || s <= 0) return null;
    return RunStep(
      kind: StepKind.values.where((k) => k.name == raw['k']).firstOrNull ?? StepKind.steady,
      seconds: s.round(),
      zone: (raw['z'] as num?)?.round().clamp(1, 5) ?? 2,
      name: raw['n'] as String? ?? 'Easy',
      low: (raw['lo'] as num?)?.round(),
      high: (raw['hi'] as num?)?.round(),
    );
  }
}

class RunPosition {
  const RunPosition({required this.index, required this.step, required this.secondsIn, required this.secondsLeft, this.next, this.over});
  final int index;
  final RunStep step;
  final int secondsIn, secondsLeft;
  final RunStep? next;

  /// Every step is done; this many seconds ago.
  final int? over;
  bool get isOver => over != null;
}

/// How the heart rate stands to the step's range.
enum RunPace { none, low, right, high }

RunPace paceOf(RunStep step, num? bpm) {
  final low = step.low, high = step.high;
  if (bpm == null || bpm <= 0 || low == null || high == null) return RunPace.none;
  if (bpm > high) return RunPace.high;
  return bpm < low && step.isWork ? RunPace.low : RunPace.right;
}

/// The zone (1–5) of [bpm]; below Zone 1 counts as Zone 1.
int zoneNumber(num bpm, List<int> lows) => lows.lastIndexWhere((low) => bpm >= low).clamp(0, 4) + 1;

/// What was measured during a run: by the watch as it went, or from Health afterwards.
class RunStats {
  const RunStats({this.average, this.max, this.kcal, this.metres, this.zoneSeconds = const [], this.target = 0, this.inRange = 0, this.above = 0, this.points = const [], this.drift, this.recovery});
  final double? average, max, kcal, metres;

  /// Seconds in zones 1–5; empty without heart rate.
  final List<int> zoneSeconds;

  /// Seconds in steps with a range, and of those in the range and over it.
  final int target, inRange, above;

  /// Heart rate at even steps from start to end; 0 where there was none.
  final List<int> points;

  /// Rise over a steady session (%), and beats dropped in the minute after it.
  final double? drift, recovery;

  bool get hasHeart => zoneSeconds.any((s) => s > 0);
  double? get inPct => target < 60 ? null : inRange / target * 100;
  double? get abovePct => target < 60 ? null : above / target * 100;

  static const maxPoints = 90;

  /// From a watch's `record` or `cardioFinish`.
  static RunStats fromJson(Map<String, Object?> m) {
    double? n(String k) => switch (m[k]) { final num x when x > 0 => x.toDouble(), _ => null };
    List<int> list(String k) => [for (final x in (m[k] as List<Object?>? ?? const [])) if (x is num) x.round()];
    final zones = list('zones');
    return RunStats(
      average: n('avg'),
      max: n('max'),
      kcal: n('kcal'),
      metres: n('metres'),
      zoneSeconds: zones.length == 5 && zones.any((z) => z > 0) ? zones : const [],
      target: n('tgt')?.round() ?? 0,
      inRange: n('in')?.round() ?? 0,
      above: n('abv')?.round() ?? 0,
      points: list('hr').take(maxPoints).toList(),
      recovery: n('hrr'),
    );
  }
}

/// A moment the clock of a run changed: from [at] on it stood at [plan] seconds, and moved or not. The phone keeps them, because a pause or a
/// skip in the middle cannot be told from the totals afterwards.
typedef RunMark = ({DateTime at, int plan, bool moving});

/// Where the run was at [t]; null while paused.
int? planSecondsAt(List<RunMark> marks, DateTime t) {
  final m = marks.lastWhere((m) => !m.at.isAfter(t), orElse: () => marks.first);
  return m.moving ? m.plan + math.max(0, t.difference(m.at).inSeconds) : null;
}

/// Works out the stats of [run] from [samples] (Health), for a session no watch recorded. Null when they are too few to say anything: under one a
/// minute, a single glance at a watch would be passed off as the whole session.
RunStats? measureRun(CardioRun run, List<RunMark> marks, List<HrSample> samples, DateTime end) {
  final within = [for (final s in samples) if (!s.at.isBefore(run.startedAt) && !s.at.isAfter(end) && s.bpm > 0) s]..sort((a, b) => a.at.compareTo(b.at));
  final minutes = run.activeSeconds(end) / 60;
  if (within.length < 5 || within.length < minutes || run.zones.length != 5) return null;
  final zones = List.filled(5, 0.0);
  var weighted = 0.0, total = 0.0, target = 0.0, inRange = 0.0, above = 0.0;
  for (final (i, s) in within.indexed) {
    final next = i + 1 < within.length ? within[i + 1].at : end;
    final dt = math.min(60.0, next.difference(s.at).inMilliseconds / 1000), at = planSecondsAt(marks, s.at);
    if (dt <= 0 || at == null) continue;
    zones[zoneNumber(s.bpm, run.zones) - 1] += dt;
    weighted += s.bpm * dt;
    total += dt;
    final pos = run.positionAt(at);
    // Warming up, walking and cooling down have nothing to hit: only the working steps count, as on the watches.
    if (pos.isOver || pos.step.byEffort || pos.step.zone < 2) continue;
    target += dt;
    if (reachesTarget(pos.step, s.bpm)) inRange += dt;
    if (overTarget(pos.step, s.bpm)) above += dt;
  }
  if (total <= 0) return null;
  return RunStats(
    average: weighted / total,
    max: sustainedPeak(within) ?? within.map((s) => s.bpm).reduce(math.max),
    zoneSeconds: [for (final z in zones) z.round()],
    target: target.round(),
    inRange: inRange.round(),
    above: above.round(),
    points: heartPoints(within, run.startedAt, end),
    recovery: hrRecoveryFromSamples(samples, end),
  );
}

/// Did [bpm] do what the step asked? A hard step is met by reaching its range: going over it is not a miss.
bool reachesTarget(RunStep s, num bpm) => switch (paceOf(s, bpm)) { RunPace.right => true, RunPace.high => s.zone >= 3, _ => false };

/// Only the easy steps can be done too hard.
bool overTarget(RunStep s, num bpm) => s.zone < 3 && paceOf(s, bpm) == RunPace.high;

/// [samples] as at most [RunStats.maxPoints] averages at even steps; 0 where there is none.
List<int> heartPoints(List<HrSample> samples, DateTime start, DateTime end) {
  final span = end.difference(start).inMilliseconds, n = math.min(RunStats.maxPoints, math.max(2, span ~/ 5000));
  if (span <= 0) return const [];
  final sum = List.filled(n, 0.0), count = List.filled(n, 0);
  for (final s in samples) {
    final i = (s.at.difference(start).inMilliseconds * n ~/ span).clamp(0, n - 1);
    sum[i] += s.bpm;
    count[i]++;
  }
  return [for (var i = 0; i < n; i++) count[i] == 0 ? 0 : (sum[i] / count[i]).round()];
}

/// The Health workout type of a machine.
String activityOf(CardioModality m) => switch (m) {
      CardioModality.outdoorRun || CardioModality.treadmill => 'running',
      CardioModality.bike => 'cycling',
      CardioModality.elliptical => 'elliptical',
      CardioModality.stairMachine => 'stairs',
    };

/// "Running", "Indoor cycling": how a session's type is called in lists.
String activityLabel(String activity, {required bool indoor}) => switch (activity) {
      'running' => indoor ? 'Treadmill run' : 'Outdoor run',
      'cycling' => indoor ? 'Indoor bike' : 'Cycling',
      'elliptical' => 'Elliptical',
      'stairs' => 'Stair machine',
      _ => 'Cardio',
    };

/// The steps of [s] with today's heart-rate ranges. [bias] (0–1) moves the bottom of each work range up ("Push harder"). Early on the ladder an
/// easy run may drift into Zone 3: walk-runs are allowed that, because a beginner's heart rate jumps as soon as they run.
List<RunStep> runSteps(PlannedSession s, HrZones zones, {double bias = 0}) => [
      for (final x in s.steps)
        () {
          final z = zones.zone(x.zone.clamp(1, 5));
          final work = x.kind == StepKind.steady || x.kind == StepKind.work;
          final easyOnRamp = x.zone == 2 && work && (s.ladderStep ?? 99) <= 4;
          // Below Zone 1 is fine for the easy parts; the range starts at a number a person can read.
          return RunStep(
            kind: x.kind,
            seconds: x.seconds,
            zone: x.zone,
            name: stepName(x),
            low: x.byEffort ? null : work && bias > 0 ? (z.low + (z.high - z.low) * bias).round() : z.low,
            high: x.byEffort ? null : easyOnRamp ? zones.zone(3).high : z.high,
          );
        }(),
    ];

/// An easy session outside any plan.
PlannedSession easySession(int minutes, CardioModality m) => PlannedSession(
      week: 0,
      dayOffset: 0,
      weekday: 1,
      type: m.isRunning ? SessionType.easy : SessionType.steadyMachine,
      modality: m,
      blocks: [
        const StepBlock([SessionStep(StepKind.warmup, PlanConfig.warmupMin * 60, 1, 'easy warm-up')]),
        StepBlock([SessionStep(StepKind.steady, math.max(5, minutes - PlanConfig.warmupMin - PlanConfig.cooldownMin) * 60, 2, 'steady')]),
        const StepBlock([SessionStep(StepKind.cooldown, PlanConfig.cooldownMin * 60, 1, 'easy cool-down')]),
      ],
      why: 'Easy cardio, whenever you feel like it.',
    );

/// The run of [session] on its machine.
CardioRun buildRun(PlannedSession session, HrZones zones, {required String id, required DateTime at, String? key, String? option, double bias = 0}) => CardioRun(
      id: id,
      key: key,
      title: runTitle(session),
      activity: activityOf(session.modality),
      indoor: session.modality != CardioModality.outdoorRun,
      steps: runSteps(session, zones, bias: bias),
      startedAt: at,
      option: option,
      machine: session.modality.name,
      zones: [for (final z in zones.zones) z.low],
    );

/// The name without the minutes: "Easy walk-run", "Hard intervals".
String runTitle(PlannedSession s) => sessionHeadline(s).split(' · ').first;
