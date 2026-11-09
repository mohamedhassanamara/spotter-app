import 'modality.dart';
import 'plan_models.dart';
import 'zones.dart';

/// Plain-language text for sessions. Jargon ("Zone 2", load) stays in the details view.
String zoneWord(int zone) => switch (zone) { 1 => 'Very easy', 2 => 'Easy', 3 => 'Moderate', 4 => 'Hard', _ => 'Very hard' };

/// What the effort should feel like (the talk test).
String effortCue(int zone) => switch (zone) {
      1 => 'you can chat easily',
      2 => 'you can still talk',
      3 => 'talking gets choppy',
      4 => 'you can say a few words',
      _ => 'no talking',
    };

/// "Easy (142–154 bpm)". [zones] must already be the right ones for the modality.
String zoneLabel(int zone, HrZones zones) => '${zoneWord(zone)} (${zones.zone(zone).low}–${zones.zone(zone).high} bpm)';

String _dur(int seconds) {
  if (seconds < 60) return '$seconds s';
  final m = seconds / 60;
  return m == m.roundToDouble() ? '${m.round()} min' : '${m.toStringAsFixed(1)} min';
}

/// The zone a session is mostly about: its work or steady blocks.
int mainZone(PlannedSession s) {
  final work = s.steps.where((x) => x.kind == StepKind.work || x.kind == StepKind.steady).toList();
  if (work.isEmpty) return 2;
  final byZone = <int, int>{};
  for (final w in work) {
    byZone[w.zone] = (byZone[w.zone] ?? 0) + w.seconds;
  }
  // Hard sessions are about their hard zone; otherwise the zone with the most time.
  final hard = work.where((x) => x.zone >= 3).toList();
  if (hard.isNotEmpty && !s.isGoalEvent) return hard.map((x) => x.zone).reduce((a, b) => a > b ? a : b);
  return byZone.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
}

String _onMachine(CardioModality m) => switch (m) {
      CardioModality.outdoorRun => 'outside',
      CardioModality.treadmill => 'on the treadmill',
      CardioModality.bike => 'on the bike',
      CardioModality.stairMachine => 'on the stair machine',
      CardioModality.elliptical => 'on the elliptical',
    };

/// "30 min easy walk-run" style headline.
String sessionTitle(PlannedSession s) {
  if (s.title != null) return s.title!;
  final min = s.minutes;
  return switch (s.type) {
    SessionType.runWalk => '$min min easy walk-run',
    SessionType.easy => '$min min easy run',
    SessionType.longEasy => '$min min long easy session',
    SessionType.recovery => '$min min very easy recovery',
    SessionType.tempo => '$min min steady-effort blocks',
    SessionType.intervals => '$min min hard intervals',
    SessionType.steadyMachine => '$min min easy cardio',
    SessionType.machineIntervals => '$min min faster / slower',
    SessionType.sprints => '$min min sprints',
  };
}

/// The header of the live screen: "Very easy recovery · 30 min" (a custom title as it is). Wraps at word boundaries, never "30 min very easy r…".
String sessionHeadline(PlannedSession s) {
  if (s.title != null) return s.title!;
  final name = switch (s.type) {
    SessionType.runWalk => 'Easy walk-run',
    SessionType.easy => 'Easy run',
    SessionType.longEasy => 'Long easy session',
    SessionType.recovery => 'Very easy recovery',
    SessionType.tempo => 'Steady-effort blocks',
    SessionType.intervals => 'Hard intervals',
    SessionType.steadyMachine => 'Easy cardio',
    SessionType.machineIntervals => 'Faster / slower',
    SessionType.sprints => 'Sprints',
  };
  return '$name · ${s.minutes} min';
}

/// A very short label for a step on the timeline: "W" (warm-up), "C" (cool-down), "Run", "Walk"...
String stepShortName(SessionStep s) {
  switch (s.label) {
    case 'easy warm-up':
      return 'W';
    case 'easy cool-down':
      return 'C';
    case 'run':
      return 'Run';
    case 'walk':
      return 'Walk';
    case 'faster':
      return 'Fast';
    case 'slower':
      return 'Slow';
    case 'hard':
      return 'Hard';
    case 'easy':
      return 'Easy';
    case 'tempo':
      return 'Steady';
    case 'all-out sprint':
      return 'Sprint';
    case 'goal effort':
      return 'Goal';
  }
  if (s.kind == StepKind.recovery) return 'Rest';
  if (s.kind == StepKind.warmup) return 'W';
  if (s.kind == StepKind.cooldown) return 'C';
  return switch (s.zone) { 1 => 'Easy', 2 => 'Easy', 3 => 'Steady', 4 => 'Hard', _ => 'Max' };
}

String _stepText(SessionStep x, {bool short = false}) {
  if (x.kind == StepKind.work && x.byEffort) return '${x.seconds} s ${x.label}';
  final verb = switch (x.label) {
    'run' => 'run',
    'walk' => 'walk',
    'faster' => 'faster',
    'slower' => 'slower',
    'hard' => 'hard',
    'easy' => 'easy',
    _ => x.label,
  };
  return '${_dur(x.seconds)} $verb';
}

/// One line that says exactly what to do, e.g. "Run 1 min, walk 2 min, repeat 8×".
String sessionInstruction(PlannedSession s) {
  final main = s.blocks.length > 2 ? s.blocks.sublist(1, s.blocks.length - 1) : s.blocks;
  final parts = <String>[];
  for (final b in main) {
    if (b.reps == 1 && b.steps.length == 1) {
      final x = b.steps.first;
      parts.add(x.kind == StepKind.steady ? '${_dur(x.seconds)} ${x.zone <= 1 ? 'very easy' : x.zone == 2 ? 'easy' : 'at a steady effort'}' : _stepText(x));
    } else {
      final inner = b.steps.map(_stepText).join(', ');
      final capital = inner.isEmpty ? inner : inner[0].toUpperCase() + inner.substring(1);
      parts.add(b.reps > 1 ? '$capital, repeat ${b.reps}×' : capital);
    }
  }
  final text = parts.join(', then ');
  return text.isEmpty ? '' : text[0].toUpperCase() + text.substring(1);
}

/// Full plain structure including warm-up and cool-down.
String sessionStructure(PlannedSession s) => [
      for (final b in s.blocks)
        if (b.reps == 1 && b.steps.length == 1) (b.steps.first.kind == StepKind.warmup ? '${_dur(b.steps.first.seconds)} easy warm-up' : b.steps.first.kind == StepKind.cooldown ? '${_dur(b.steps.first.seconds)} easy cool-down' : _stepText(b.steps.first)) else '${b.reps}× (${b.steps.map(_stepText).join(', ')})',
    ].join(' · ');

/// "Easy (142–154 bpm) · you can still talk" for the main effort. Sprints say effort, not bpm.
String howHard(PlannedSession s, HrZones zones) {
  if (s.isSprint) return 'All-out sprints. Judge by effort, not heart rate; rest until your heart rate is below ${zones.zone(2).high} bpm.';
  final z = mainZone(s);
  return '${zoneLabel(z, zones)} · ${effortCue(z)}';
}

String whereText(PlannedSession s) => _onMachine(s.modality);

/// A short, plain name for a step on the live screen.
String stepName(SessionStep s) {
  switch (s.label) {
    case 'easy warm-up':
      return 'Warm up';
    case 'easy cool-down':
      return 'Cool down';
    case 'run':
      return 'Run';
    case 'walk':
      return 'Walk';
    case 'faster':
      return 'Faster';
    case 'slower':
      return 'Slower';
    case 'hard':
      return 'Hard';
    case 'easy':
      return 'Easy';
    case 'tempo':
      return 'Steady effort';
    case 'all-out sprint':
      return 'SPRINT';
    case 'goal effort':
      return 'Goal effort';
  }
  if (s.kind == StepKind.recovery) return 'Recover';
  return switch (s.zone) { 1 => 'Very easy', 2 => 'Easy', 3 => 'Steady effort', 4 => 'Hard', _ => 'Very hard' };
}
