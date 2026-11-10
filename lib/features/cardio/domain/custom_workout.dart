import 'modality.dart';
import 'plan_models.dart';
import 'session_text.dart';
import 'zones.dart';

/// One step of the custom workout Spotter sends to the Watch (WorkoutKit).
class WorkoutStep {
  const WorkoutStep({required this.kind, required this.seconds, required this.label, required this.zone, this.hrLow, this.hrHigh});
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
class WorkoutBlock {
  const WorkoutBlock(this.steps, this.reps);
  final List<WorkoutStep> steps;
  final int reps;
}

/// The custom workout Spotter schedules with WorkoutKit: warm-up, blocks of work/recovery steps with heart-rate range alerts, cool-down.
class CustomWorkout {
  const CustomWorkout({required this.name, required this.activity, required this.indoor, required this.warmup, required this.blocks, required this.cooldown});
  final String name;

  /// running | cycling | elliptical | stairs
  final String activity;
  final bool indoor;
  final WorkoutStep? warmup;
  final List<WorkoutBlock> blocks;
  final WorkoutStep? cooldown;

  /// Every step in order, repeats unrolled (for the list and the follow-along).
  List<WorkoutStep> get flat => [?warmup, for (final b in blocks) for (var i = 0; i < b.reps; i++) ...b.steps, ?cooldown];
  int get seconds => flat.fold(0, (a, s) => a + s.seconds);

  Map<String, Object?> toChannel(DateTime when) {
    Map<String, Object?> step(WorkoutStep s) => {
          'seconds': s.seconds.toDouble(),
          'kind': s.kind == StepKind.recovery ? 'recovery' : 'work',
          'label': s.label,
          if (s.hrLow != null) 'hrLow': s.hrLow!.toDouble(),
          if (s.hrHigh != null) 'hrHigh': s.hrHigh!.toDouble(),
        };
    return {
      'name': name,
      'activity': activity,
      'indoor': indoor,
      if (warmup != null) 'warmup': step(warmup!),
      if (cooldown != null) 'cooldown': step(cooldown!),
      'blocks': [for (final b in blocks) {'reps': b.reps, 'steps': [for (final s in b.steps) step(s)]}],
      'date': when.millisecondsSinceEpoch.toDouble(),
    };
  }
}

/// WorkoutKit activity per machine (the closest supported type; the support table in `integration_test/workoutkit_support_test.dart`).
String workoutActivityFor(CardioModality m) => switch (m) {
      CardioModality.outdoorRun || CardioModality.treadmill => 'running',
      CardioModality.bike => 'cycling',
      CardioModality.elliptical => 'elliptical',
      CardioModality.stairMachine => 'stairs',
    };

/// Builds the Watch workout for [s]. [rangeBias] (0–1) moves the alert to the upper part of each steady/work zone ("Push harder" on steady sessions).
CustomWorkout buildCustomWorkout(PlannedSession s, HrZones zones, {double rangeBias = 0, String? name}) {
  WorkoutStep step(SessionStep x) {
    final z = zones.zone(x.zone.clamp(1, 5));
    final biased = (x.kind == StepKind.steady || x.kind == StepKind.work) && rangeBias > 0;
    final low = biased ? (z.low + (z.high - z.low) * rangeBias).round() : z.low;
    return WorkoutStep(
      kind: x.kind,
      seconds: x.seconds,
      label: x.label,
      zone: x.zone,
      hrLow: x.byEffort ? null : low,
      hrHigh: x.byEffort ? null : z.high,
    );
  }

  WorkoutStep? warmup;
  WorkoutStep? cooldown;
  final blocks = <WorkoutBlock>[];
  for (var i = 0; i < s.blocks.length; i++) {
    final b = s.blocks[i];
    final single = b.reps == 1 && b.steps.length == 1;
    if (single && i == 0 && b.steps.first.kind == StepKind.warmup) {
      warmup = step(b.steps.first);
    } else if (single && i == s.blocks.length - 1 && b.steps.first.kind == StepKind.cooldown) {
      cooldown = step(b.steps.first);
    } else {
      blocks.add(WorkoutBlock([for (final x in b.steps) step(x)], b.reps));
    }
  }
  return CustomWorkout(
    name: name ?? workoutNameFor(s),
    activity: workoutActivityFor(s.modality),
    indoor: s.modality != CardioModality.outdoorRun,
    warmup: warmup,
    blocks: blocks,
    cooldown: cooldown,
  );
}

/// The name of the workout on the Watch: "Spotter · Easy 30".
String workoutNameFor(PlannedSession s) => 'Spotter · ${sessionTitle(s)}';
