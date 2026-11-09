import 'modality.dart';
import 'plan_models.dart';
import 'zones.dart';

/// One step of the custom workout as the Watch will run it.
class WatchStep {
  const WatchStep({required this.kind, required this.seconds, required this.label, required this.zone, this.hrLow, this.hrHigh});
  final StepKind kind;
  final int seconds;
  final String label;
  final int zone;

  /// The heart-rate range alert in bpm (null for steps that go by effort).
  final int? hrLow;
  final int? hrHigh;

  String get range => hrLow == null ? 'by effort' : '$hrLow–$hrHigh bpm';
}

/// A repeated group of steps ("4 ×").
class WatchBlock {
  const WatchBlock(this.steps, this.reps);
  final List<WatchStep> steps;
  final int reps;
}

/// The steps of a session as the Watch app runs them: warm-up, blocks of work/recovery steps with heart-rate range alerts, cool-down.
class WatchWorkout {
  const WatchWorkout({required this.name, required this.activity, required this.indoor, required this.warmup, required this.blocks, required this.cooldown});
  final String name;

  /// running | cycling | elliptical | stairs
  final String activity;
  final bool indoor;
  final WatchStep? warmup;
  final List<WatchBlock> blocks;
  final WatchStep? cooldown;

  /// Every step in order, repeats unrolled (for the list and the follow-along).
  List<WatchStep> get flat => [?warmup, for (final b in blocks) for (var i = 0; i < b.reps; i++) ...b.steps, ?cooldown];
  int get seconds => flat.fold(0, (a, s) => a + s.seconds);
}

/// Activity per machine (HealthKit activity types, by name).
String watchActivityFor(CardioModality m) => switch (m) {
      CardioModality.outdoorRun || CardioModality.treadmill => 'running',
      CardioModality.bike => 'cycling',
      CardioModality.elliptical => 'elliptical',
      CardioModality.stairMachine => 'stairs',
    };

/// Builds the Watch workout for [s]. [rangeBias] (0–1) moves the alert to the upper part of each steady/work zone ("Push harder" on steady sessions).
WatchWorkout buildWatchWorkout(PlannedSession s, HrZones zones, {double rangeBias = 0, String? name}) {
  WatchStep step(SessionStep x) {
    final z = zones.zone(x.zone.clamp(1, 5));
    final biased = (x.kind == StepKind.steady || x.kind == StepKind.work) && rangeBias > 0;
    final low = biased ? (z.low + (z.high - z.low) * rangeBias).round() : z.low;
    return WatchStep(
      kind: x.kind,
      seconds: x.seconds,
      label: x.label,
      zone: x.zone,
      hrLow: x.byEffort ? null : low,
      hrHigh: x.byEffort ? null : z.high,
    );
  }

  WatchStep? warmup;
  WatchStep? cooldown;
  final blocks = <WatchBlock>[];
  for (var i = 0; i < s.blocks.length; i++) {
    final b = s.blocks[i];
    final single = b.reps == 1 && b.steps.length == 1;
    if (single && i == 0 && b.steps.first.kind == StepKind.warmup) {
      warmup = step(b.steps.first);
    } else if (single && i == s.blocks.length - 1 && b.steps.first.kind == StepKind.cooldown) {
      cooldown = step(b.steps.first);
    } else {
      blocks.add(WatchBlock([for (final x in b.steps) step(x)], b.reps));
    }
  }
  return WatchWorkout(
    name: name ?? 'Spotter · ${s.title ?? s.type.label}',
    activity: watchActivityFor(s.modality),
    indoor: s.modality != CardioModality.outdoorRun,
    warmup: warmup,
    blocks: blocks,
    cooldown: cooldown,
  );
}
