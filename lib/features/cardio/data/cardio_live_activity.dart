import '../../../core/live_activity/live_activity_service.dart';
import '../domain/live_session.dart';
import '../domain/live_status.dart';
import '../domain/plan_models.dart';
import '../domain/session_text.dart';
import '../domain/zones.dart';

String _mmss(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

/// The cardio layout of the Live Activity: the step name, a big countdown, the target zone and a "Next:" line. Same fixed three
/// rows as the lifting activity (the lock screen gives it about 160 pt).
WorkoutActivity cardioActivity({
  required String title,
  required LiveStep step,
  required HrZones zones,
  required DateTime startedAt,
  required DateTime now,
  bool paused = false,
  int? hr,
  DateTime? hrAt,
}) {
  final s = step.step;
  final target = s.byEffort
      ? (s.kind == StepKind.work ? 'All-out: effort, not heart rate' : 'Recover fully')
      : '${zoneWord(s.zone)} · ${zones.zone(s.zone).low}–${zones.zone(s.zone).high} bpm';
  final next = step.finished ? 'Done: finish when ready.' : step.next == null ? 'Last step' : 'Next: ${stepName(step.next!)}${step.next!.byEffort ? '' : ' ${_mmss(step.next!.seconds)}'}';
  return WorkoutActivity(
    phase: 'cardio',
    workoutName: title,
    exerciseName: paused ? 'Paused' : stepName(s),
    nextTarget: paused ? 'Paused: resume in Spotter' : next,
    setLabel: target,
    workoutStart: startedAt,
    restStart: now.subtract(Duration(seconds: step.secondsIn)),
    restEnd: paused ? now.subtract(Duration(seconds: step.secondsIn)) : now.add(Duration(seconds: step.secondsLeft)),
    hr: hr,
    hrZone: hr == null ? 0 : zoneNumberFor(zones, hr),
    hrAt: hr == null ? null : hrAt,
  );
}

