import 'live_session.dart';
import 'plan_models.dart';
import 'zones.dart';

/// What the big status line says and which color it takes.
enum LiveHint { inZone, easeOff, pickUp, walkUntil, byFeel, effort }

class LiveStatus {
  const LiveStatus(this.hint, this.text);
  final LiveHint hint;
  final String text;
}

/// The one line of instruction under the zone gauge. Without a usable heart rate ([bpm] null: none yet, or stale) it goes by feel and the timer.
/// [hasLevels]: on a machine with levels, "ease off" also says "lower the level" (and "pick it up" "raise it").
LiveStatus liveStatus({required SessionStep step, required HrZones zones, required double? bpm, bool hasLevels = false, int? ladderStep}) {
  if (step.byEffort) {
    if (step.kind == StepKind.recovery && step.gateZone != null && bpm != null) {
      final gate = zones.zone(step.gateZone!).high;
      return bpm < gate
          ? LiveStatus(LiveHint.inZone, 'Below $gate bpm: start the next sprint when you are ready')
          : LiveStatus(LiveHint.easeOff, 'Keep recovering until HR is below $gate');
    }
    return const LiveStatus(LiveHint.effort, 'Judge this one by effort, not heart rate');
  }
  if (bpm == null) return const LiveStatus(LiveHint.byFeel, 'Go by feel and the timer');
  final g = guidance(step: step, zones: zones, bpm: bpm, ladderStep: ladderStep);
  switch (g.hint) {
    case HrHint.inRange:
      return const LiveStatus(LiveHint.inZone, 'In zone ✓');
    case HrHint.tooHigh:
      if (step.label == 'run') {
        return LiveStatus(LiveHint.walkUntil, 'Walk until HR drops below ${_top(step, zones, ladderStep)}');
      }
      return LiveStatus(LiveHint.easeOff, hasLevels ? 'Ease off: slow down or lower the level' : 'Ease off: slow down');
    case HrHint.tooLow:
      return LiveStatus(LiveHint.pickUp, hasLevels ? 'Pick it up: go a bit faster or raise the level' : 'Pick it up: go a bit faster');
    case HrHint.none:
      return const LiveStatus(LiveHint.byFeel, 'Go by feel and the timer');
  }
}

/// The top of the step's target range (a Zone 2 target accepts Zone 3 early on the ladder, as in the guidance).
int _top(SessionStep step, HrZones zones, int? ladderStep) {
  if (step.zone == 2 && ladderStep != null && ladderStep <= 4) return zones.zone(3).high;
  return zones.zone(step.zone <= 1 ? 2 : step.zone).high;
}

/// The zone (1–5) of [bpm]: below Zone 1 counts as 1 (very easy), above Zone 5's top as 5.
int zoneNumberFor(HrZones zones, num bpm) => zones.zoneOf(bpm)?.number ?? (bpm < zones.zone(1).low ? 1 : 5);
