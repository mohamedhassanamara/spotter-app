import 'live_session.dart';
import 'plan_models.dart';
import 'watch_messages.dart';

/// What the phone should show after hearing from the Watch again.
class WatchResync {
  const WatchResync({required this.elapsed, required this.stepIndex, required this.paused, required this.ended, required this.adopted});

  /// Active seconds now.
  final int elapsed;
  final int stepIndex;
  final bool paused;

  /// The Watch says the session is over (ended, saved or discarded there): the phone runs its after-workout flow.
  final bool ended;

  /// The Watch's elapsed time replaced the phone's (the phone had drifted or been away).
  final bool adopted;
}

/// The Watch is the authority on the session: it kept recording while the phone was away (link down, app killed). After a reconnect
/// the phone takes the Watch's elapsed time, brought up to now when the message is old, unless the two agree within [tolerance].
WatchResync resyncWithWatch({
  required PlannedSession plan,
  required int phoneElapsed,
  required bool phonePaused,
  required WatchState snapshot,
  required DateTime now,
  int tolerance = 2,
}) {
  final over = snapshot.phase.isOver;
  final paused = snapshot.phase == WatchPhase.paused;
  final age = snapshot.latency(now).inMilliseconds / 1000;
  // A running Watch moved on since the message was sent.
  final watchNow = snapshot.phase == WatchPhase.running ? snapshot.elapsed + age : snapshot.elapsed;
  final adopt = over || (watchNow - phoneElapsed).abs() >= tolerance || paused != phonePaused;
  final elapsed = (adopt ? watchNow : phoneElapsed.toDouble()).floor().clamp(0, 1 << 30);
  return WatchResync(
    elapsed: elapsed,
    stepIndex: liveStepAt(plan, elapsed).index,
    paused: paused,
    ended: over,
    adopted: adopt && (watchNow - phoneElapsed).abs() >= tolerance,
  );
}
