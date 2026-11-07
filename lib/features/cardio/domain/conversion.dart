import 'modality.dart';
import 'plan_models.dart';
import 'questionnaire.dart';

/// Machines a session may be done on. Distance-goal plans only offer outdoor run ↔ treadmill;
/// health plans offer every machine the user owns.
List<CardioModality> modalityOptions(Questionnaire q) {
  final own = q.equipment.available;
  if (q.isDistance) return [for (final m in own) if (m.isRunning) m];
  return own;
}

/// Short note when the stimulus changes. Null when nothing material changes.
String? conversionNote(CardioModality from, CardioModality to) {
  if (from == to) return null;
  if (from.isRunning && to.isRunning) return to == CardioModality.treadmill ? 'Treadmill: same running, you control speed and incline.' : 'Outside: same running, with real terrain and wind.';
  return switch (to) {
    CardioModality.bike => 'Bike: lower impact, same aerobic goal.',
    CardioModality.elliptical => 'Elliptical: lower impact, same aerobic goal.',
    CardioModality.stairMachine => 'Stair machine: more glutes and quads, same aerobic goal.',
    CardioModality.treadmill => 'Treadmill: walking or running, you control speed and incline.',
    CardioModality.outdoorRun => 'Outside: running or brisk walking, same aerobic goal.',
  };
}

/// Moves [s] to [target], keeping the goal: the same total time and the same zone structure.
///
/// - A walk-run on a machine becomes **faster / slower** intervals with the same timings: the
///   faster segments are the run zone, the slower ones an easy level.
/// - Steady sessions stay steady; hard sessions keep their structure.
/// - Between outdoor and treadmill nothing but the place changes.
PlannedSession convertSession(PlannedSession s, CardioModality target) {
  if (s.modality == target) return s;
  final note = conversionNote(s.modality, target);
  final goingToMachine = !target.isRunning;
  var blocks = s.blocks;
  var type = s.type;
  if (s.type == SessionType.runWalk && goingToMachine) {
    type = SessionType.machineIntervals;
    blocks = [
      for (final b in s.blocks)
        StepBlock([
          for (final x in b.steps)
            if (x.label == 'run')
              SessionStep(x.kind, x.seconds, x.zone, 'faster')
            else if (x.label == 'walk')
              SessionStep(x.kind, x.seconds, x.zone, 'slower')
            else
              x,
        ], reps: b.reps),
    ];
  } else if (s.type == SessionType.easy && goingToMachine) {
    type = SessionType.steadyMachine;
  } else if (s.type == SessionType.steadyMachine && target.isRunning) {
    type = SessionType.easy;
  }
  return s.copyWith(modality: target, type: type, blocks: blocks, adjustment: note);
}
