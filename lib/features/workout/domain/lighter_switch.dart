import 'dart:math' as math;

import '../../../core/db/database.dart';
import '../../coach/domain/suggestion_engine.dart';
import '../data/session_repository.dart';
import 'drop_suggestions.dart';
import 'set_kinds.dart';

/// On [WorkoutSet.technique]: the drop, or the second half after a short pause, that finishes the work of a lighter day's set. Part of
/// the plan, unlike a drop that is only suggested.
const String lighterDropTechnique = 'lighter_drop';
const String lighterSplitTechnique = 'lighter_split';

bool isLighterFollowUp(WorkoutSet s) => s.technique == lighterDropTechnique || s.technique == lighterSplitTechnique;

/// A drop whose weight the plan chose: never worked out again from the set above it.
bool isPlannedDrop(WorkoutSet s) => s.technique == suggestedDropTechnique || isLighterFollowUp(s);

/// A set as the other plan has it.
typedef OtherSet = ({double weight, int reps, int rir, ({double weight, int reps, int rir})? full, DropTarget? drop});

/// A Yellow or Red day's exercise between its two plans: the lighter one, and last time's weights. Only sets not done yet change, and never
/// one the lifter already changed by hand.
class LighterSwitch {
  LighterSwitch._(this.info, this.others, this.isFull, this.done, this.feltEasy);

  /// Null when this exercise has no lighter plan today.
  static LighterSwitch? of(ActiveExercise ex) {
    final info = ex.suggestion?.lighterDay, targets = ex.suggestion?.setTargets ?? const <SetTarget>[];
    if (info == null || targets.isEmpty) return null;
    final others = <int, OtherSet>{};
    var lighterLeft = false, easy = false, i = 0, done = 0.0;
    for (final s in ex.sets) {
      if (s.completed && !s.isWarmup && s.kind != SetKind.hold) done += info.of(s.weight, s.reps);
      if (!s.isWorkingSet) continue;
      final t = targets[math.min(i++, targets.length - 1)];
      if (s.completed) {
        // The last set done says how the day really is.
        final asked = s.targetRir ?? ex.row.targetRir, rpe = s.rpe;
        easy = (rpe != null && 10 - rpe >= asked + 1 && s.reps >= (s.suggestedReps ?? 0)) || s.reps >= (s.suggestedReps ?? s.reps) + 2;
        continue;
      }
      if (s.suggestedWeight == null || (s.weight - s.suggestedWeight!).abs() > 0.01 || s.reps != s.suggestedReps) continue;
      final w = s.fullWeight;
      if (w != null) {
        lighterLeft = true;
        others[s.id] = (weight: w, reps: s.fullReps ?? s.reps, rir: s.fullRir ?? ex.row.targetRir, full: null, drop: null);
      } else if (t.full case final full?) {
        others[s.id] = (weight: t.weight, reps: t.reps, rir: t.rir, full: full, drop: t.drop);
      }
    }
    return LighterSwitch._(info, others, others.isNotEmpty && !lighterLeft, done, easy && lighterLeft);
  }

  final LighterDayInfo info;

  /// The open sets that can change, by id.
  final Map<int, OtherSet> others;

  /// The open sets are at last time's weights, as the lifter chose.
  final bool isFull;

  /// The work done so far, counted like [LighterDayInfo.before].
  final double done;

  /// The set just done left more than planned: a good moment to go back to last time's weights.
  final bool feltEasy;

  bool get canSwitch => others.isNotEmpty;
  bool get beaten => done > info.before + 0.01;
}
