import 'plan_models.dart';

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

/// Pure timeline of a session at [elapsed] seconds: for the optional follow-along timer.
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
