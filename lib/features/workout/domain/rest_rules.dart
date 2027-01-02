import '../../../core/db/database.dart';
import '../data/session_repository.dart';
import '../../coach/domain/lighter_day.dart';
import 'lighter_switch.dart';
import 'set_kinds.dart';
import 'superset_rounds.dart';

/// Rest around warm-up sets. The Min-Max program (both PDFs, "Rest" in How to Run this Program) says: "Between working sets:
/// follow the listed rest time. **Between warm-up sets: rest 0–60 seconds.** Between exercises: rest 1–2 minutes as needed."
/// It says nothing about the rest between the last warm-up and the first working set, so that one is this app's choice. Round 3 item 6:
/// no timer at all between warm-ups (the lifter goes straight on, as in the program's "0 seconds" end of that range); one rest of 1:30 after the last
/// warm-up, before the first working set.
/// (docs/DECISIONS.md, "Rest after warm-ups")
class WarmupRest {
  const WarmupRest._();

  /// Between the last warm-up and the first working set: not in the program; 1:30 for the heavier first set.
  static const int beforeFirstWorking = 90;

  /// The rest to run after the warm-up [done] of [sets] (the exercise's sets in order): 1:30 when the next set is the first
  /// working set, none between warm-ups, none after the last set or before a follow-up (drop, myo, hold).
  static int? after(List<WorkoutSet> sets, WorkoutSet done) {
    final i = sets.indexWhere((s) => s.id == done.id);
    if (i < 0 || i + 1 >= sets.length) return null;
    final next = sets[i + 1];
    if (next.isFollowUp || next.isWarmup) return null;
    return beforeFirstWorking;
  }
}

/// Rest after a set (section 6), in seconds; null for none: none before a drop set or a hold, 5 s before a myo-rep cycle, 20 s
/// before the second half of a split set, and in a
/// superset none until the round is done (one set of each partner), then the longest rest of the group.
/// With [assumeRound], the partners are taken as done up to here: the rest this set will have when the workout is done in order.
int? restAfterSet(ActiveSession session, ActiveExercise ex, WorkoutSet s, {bool assumeRound = false}) {
  if (!ex.row.restEnabled) return null;
  if (s.isWarmup) {
    // Warm-ups: no timer between them; one 1:30 rest after the last one, before the first working set.
    return WarmupRest.after(ex.sets, s);
  }
  final idx = ex.sets.indexWhere((x) => x.id == s.id);
  final nextSet = idx >= 0 && idx + 1 < ex.sets.length ? ex.sets[idx + 1] : null;
  if (nextSet != null && nextSet.isFollowUp) {
    return nextSet.kind == SetKind.myo ? myoRestSeconds : nextSet.technique == lighterSplitTechnique ? LighterDay.pause : null;
  }
  final group = ex.row.supersetGroup;
  if (group == null) return ex.row.restSeconds;
  final members = session.exercises.where((e) => e.row.supersetGroup == group).toList();
  final done = assumeRound ? supersetRoundLast(members, s.id) : supersetRoundDone(members, ex.row.id, s.id);
  return done ? members.map((e) => e.row.restSeconds).reduce((a, b) => a > b ? a : b) : null;
}
