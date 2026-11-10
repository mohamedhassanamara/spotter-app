import 'custom_workout.dart';
import 'modality.dart';
import 'plan_models.dart';
import 'session_text.dart';

/// The workout type to pick in Apple's Workout app for a machine (the names the Workout app shows; they can differ slightly by watchOS version).
String appleWorkoutType(CardioModality m) => switch (m) {
      CardioModality.outdoorRun => 'Outdoor Run',
      CardioModality.treadmill => 'Indoor Run',
      CardioModality.bike => 'Indoor Cycle',
      CardioModality.stairMachine => 'Stair Stepper',
      CardioModality.elliptical => 'Elliptical',
    };

String _clock(int s) => s >= 60 && s % 60 == 0 ? '${s ~/ 60}:00' : '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

String _kindWord(StepKind k) => switch (k) {
      StepKind.warmup => 'Warm-up',
      StepKind.work => 'Work',
      StepKind.recovery => 'Recovery',
      StepKind.steady => 'Steady',
      StepKind.cooldown => 'Cool-down',
    };

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// One step as a line of the recipe: "Work 1:00 · Run · Easy 142–154 bpm", "Recovery 2:00 · Walk · below 130 bpm".
String recipeStepLine(WorkoutStep s) {
  final target = s.hrLow == null
      ? 'by effort'
      : s.zone <= 1
          ? 'below ${s.hrHigh} bpm'
          : '${zoneWord(s.zone)} ${s.hrLow}–${s.hrHigh} bpm';
  return '${_kindWord(s.kind)} ${_clock(s.seconds)} · ${_cap(s.label)} · $target';
}

/// The steps as a numbered list's lines: every step once, and "× 8" after a repeated block.
List<String> recipeLines(CustomWorkout w) => [
      if (w.warmup != null) recipeStepLine(w.warmup!),
      for (final b in w.blocks) ...[
        for (final s in b.steps) recipeStepLine(s),
        if (b.reps > 1) '× ${b.reps}',
      ],
      if (w.cooldown != null) recipeStepLine(w.cooldown!),
    ];

/// The whole recipe as plain text (the "Copy as text" button).
String recipeText(CustomWorkout w, CardioModality machine, {String? level}) {
  final lines = recipeLines(w);
  return [
    'Workout name: ${w.name}',
    'Workout type: ${appleWorkoutType(machine)}',
    'Total: ${w.seconds ~/ 60} min',
    '',
    for (var i = 0, n = 0; i < lines.length; i++) lines[i].startsWith('×') ? '   ${lines[i]}' : '${++n}. ${lines[i]}',
    if (level != null) '',
    ?level,
  ].join('\n');
}

/// What the machine's level hint says (the plan's own words for the session), when the machine has levels.
String? levelHint(PlannedSession s, CardioModality m) {
  if (m.isRunning) return null;
  return 'Set the level so your heart rate sits in the range of each step; adjust it after the first minute.';
}
