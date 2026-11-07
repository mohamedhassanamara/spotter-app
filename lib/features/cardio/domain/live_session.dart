import 'plan_models.dart';
import 'zones.dart';

/// Where a live session is at [elapsed] seconds of active time.
class LiveStep {
  const LiveStep({required this.index, required this.step, required this.secondsLeft, required this.secondsIn, required this.next, required this.totalLeft, required this.finished});
  final int index;
  final SessionStep step;
  final int secondsLeft;
  final int secondsIn;
  final SessionStep? next;
  final int totalLeft;
  final bool finished;
}

/// Pure timeline for the phone screen: works with timers alone (no Watch, no heart rate).
LiveStep liveStepAt(PlannedSession s, int elapsed) {
  final steps = s.steps;
  var t = 0;
  for (var i = 0; i < steps.length; i++) {
    final end = t + steps[i].seconds;
    if (elapsed < end) {
      return LiveStep(index: i, step: steps[i], secondsLeft: end - elapsed, secondsIn: elapsed - t, next: i + 1 < steps.length ? steps[i + 1] : null, totalLeft: s.seconds - elapsed, finished: false);
    }
    t = end;
  }
  return LiveStep(index: steps.length - 1, step: steps.last, secondsLeft: 0, secondsIn: steps.last.seconds, next: null, totalLeft: 0, finished: true);
}

/// A sound / haptic moment.
enum CueKind { stepStart, almostDone, finished }

class Cue {
  const Cue(this.kind, this.atSecond, this.step);
  final CueKind kind;
  final int atSecond;
  final SessionStep step;
}

/// Cues in the half-open interval (from, to]: every step change, a 10-second heads-up before each
/// step of 30 seconds or more, and the end.
List<Cue> cuesBetween(PlannedSession s, int from, int to) {
  final out = <Cue>[];
  var t = 0;
  final steps = s.steps;
  for (var i = 0; i < steps.length; i++) {
    final st = steps[i];
    final start = t, end = t + st.seconds;
    if (i > 0 && start > from && start <= to) out.add(Cue(CueKind.stepStart, start, st));
    if (st.seconds >= 30 && end - 10 > from && end - 10 <= to && i < steps.length - 1) out.add(Cue(CueKind.almostDone, end - 10, st));
    t = end;
  }
  if (t > from && t <= to) out.add(Cue(CueKind.finished, t, steps.last));
  out.sort((a, b) => a.atSecond.compareTo(b.atSecond));
  return out;
}

enum HrHint { inRange, tooHigh, tooLow, none }

class HrGuidance {
  const HrGuidance(this.hint, this.text);
  final HrHint hint;
  final String text;
}

/// Live heart-rate guidance for the current step. [bpm] null = no reading (be honest: say so).
HrGuidance guidance({required SessionStep step, required HrZones zones, required double? bpm, int? ladderStep}) {
  if (step.byEffort) {
    if (step.kind == StepKind.recovery && step.gateZone != null && bpm != null) {
      final gate = zones.zone(step.gateZone!).high;
      return bpm < gate ? HrGuidance(HrHint.inRange, 'Heart rate is below $gate bpm: start the next sprint when you are ready.') : HrGuidance(HrHint.tooHigh, 'Keep recovering until your heart rate is below $gate bpm.');
    }
    return const HrGuidance(HrHint.none, 'Judge this one by effort, not heart rate.');
  }
  if (bpm == null) return const HrGuidance(HrHint.none, 'No heart rate yet: go by feel and the timer.');
  final z = zones.zone(step.zone);
  if (step.zone <= 1) {
    return bpm < zones.zone(2).low ? const HrGuidance(HrHint.inRange, 'Nice and easy.') : const HrGuidance(HrHint.tooHigh, 'Slow right down until your heart rate settles.');
  }
  final top = (step.zone == 2 && ladderStep != null && ladderStep <= 4) ? zones.zone(3).high : z.high;
  if (bpm >= top) {
    return step.label == 'run' ? const HrGuidance(HrHint.tooHigh, 'Walk until your heart rate drops back into the easy range.') : const HrGuidance(HrHint.tooHigh, 'Ease off a little: your heart rate is above the range.');
  }
  if (bpm < z.low) return HrGuidance(HrHint.tooLow, step.zone >= 3 ? 'A bit harder: you are below the range.' : 'You can go a little faster or raise the level.');
  return const HrGuidance(HrHint.inRange, 'In range: hold this.');
}
