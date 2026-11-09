import 'live_status.dart';
import 'plan_models.dart';
import 'session_text.dart';

/// "20 seconds", "1 minute", "2 minutes", "1 minute 30".
String spokenDuration(int seconds) {
  if (seconds < 60) return '$seconds seconds';
  final m = seconds ~/ 60, s = seconds % 60;
  final mins = '$m minute${m == 1 ? '' : 's'}';
  return s == 0 ? mins : '$mins $s';
}

/// What is said when a step starts: "Run, 1 minute", "Walk, 2 minutes", "Sprint".
String spokenStep(SessionStep s) {
  final name = s.byEffort && s.kind == StepKind.work ? 'Sprint' : stepName(s);
  return s.byEffort ? '$name, ${spokenDuration(s.seconds)}' : '$name, ${spokenDuration(s.seconds)}';
}

/// What is said when the guidance changes to something the person should act on (never for "in zone": silence is good news).
String? spokenGuidance(LiveHint hint) => switch (hint) {
      LiveHint.easeOff => 'Slow down',
      LiveHint.pickUp => 'Speed up',
      LiveHint.walkUntil => 'Walk',
      _ => null,
    };

/// A countdown beep: [remaining] is 3, 2 or 1 seconds before the step ends (0 = the step changes).
class CountdownCue {
  const CountdownCue(this.atSecond, this.remaining);
  final int atSecond;
  final int remaining;
}

/// The short countdown at the end of every step of 10 seconds or more, in the half-open interval (from, to]: beeps at 3, 2 and 1 second before the
/// step ends.
List<CountdownCue> countdownCues(PlannedSession s, int from, int to) {
  final out = <CountdownCue>[];
  var t = 0;
  for (final st in s.steps) {
    final end = t + st.seconds;
    if (st.seconds >= 10) {
      for (final r in [3, 2, 1]) {
        final at = end - r;
        if (at > from && at <= to) out.add(CountdownCue(at, r));
      }
    }
    t = end;
  }
  out.sort((a, b) => a.atSecond.compareTo(b.atSecond));
  return out;
}

/// Whether a guidance change should be spoken now: the hint changed to something actionable, the last spoken guidance was at least
/// [every] ago, and the step is past its first [grace] seconds (the heart rate is still catching up after a step change).
bool shouldSpeakGuidance({required LiveHint? previous, required LiveHint now, required int sinceLastSpokenSeconds, required int secondsIntoStep, int every = 30, int grace = 12}) {
  if (spokenGuidance(now) == null) return false;
  if (previous == now) return false;
  return sinceLastSpokenSeconds >= every && secondsIntoStep >= grace;
}
