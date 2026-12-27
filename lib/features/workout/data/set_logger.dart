import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/domain/plates.dart';
import '../../coach/data/coach_context.dart' show loadTypeOf;
import '../../coach/domain/guardrail.dart';
import '../../library/domain/load_kinds.dart';
import '../../program/data/program_repository.dart';
import '../domain/drop_suggestions.dart' show failureAllowed;
import '../domain/rest_preview.dart';
import '../domain/rest_rules.dart';
import '../domain/set_kinds.dart';
import '../presentation/rest_timer.dart';
import 'session_repository.dart';

final setLoggerProvider = Provider<SetLogger>((ref) => SetLogger(ref));

/// Everything that follows from ticking a set, whichever screen it was ticked on: the workout screen and the Watch both go through here,
/// so a set logged on the wrist is judged, adapted and rested exactly like one logged on the phone.
class SetLogger {
  SetLogger(this._ref);
  final Ref _ref;

  SessionRepository get _repo => _ref.read(sessionRepositoryProvider);

  /// Logs [set] and does everything after it. Used where there is no screen to add its own touches in between. [at] is when it was done.
  /// Returns true when a drop was suggested under it.
  Future<bool> log(ActiveSession session, ActiveExercise ex, WorkoutSet set, {required double? rpe, OverrideReason? reason, required DateTime at}) async {
    await _repo.completeSet(
      set,
      weight: set.weight,
      reps: set.reps,
      rpe: rpe,
      isWarmup: set.isWarmup,
      reason: reason,
      now: at,
      exerciseRepMin: ex.row.repMin,
      restEndedAt: skippedRestEnd(ex, set),
    );
    await adaptLater(ex, set);
    final drop = await suggestMissedDrop(ex, set);
    if (drop.id != null) {
      await _ref.read(restTimerProvider).stop();
    } else {
      await startRest(session, ex, set, at: at);
    }
    return drop.id != null;
  }

  /// Takes a logged set back, and its rest with it.
  Future<void> unlog(ActiveSession session, WorkoutSet s) async {
    await _repo.uncompleteSet(s.id);
    // Its rest timer goes with it (in-app, Live Activity, pending notification).
    final done = session.exercises.expand((e) => e.sets).where((x) => x.completed && x.completedAt != null && x.id != s.id).toList()
      ..sort((a, b) => a.completedAt!.compareTo(b.completedAt!));
    final latest = s.completedAt != null && (done.isEmpty || !done.last.completedAt!.isAfter(s.completedAt!));
    await _ref.read(restTimerProvider).cancelIfFor(s.id, latestDone: latest);
  }

  /// Missed reps change the later sets of this exercise (and only those).
  Future<void> adaptLater(ActiveExercise ex, WorkoutSet s) =>
      _repo.adaptLaterSets(s, grid: _ref.read(exerciseGridProvider(ex.row.exerciseId)), exerciseRepMin: ex.row.repMin);

  /// A working set below the range gets a suggested drop right under it (or a note where failure is unsafe).
  Future<({int? id, String? note})> suggestMissedDrop(ActiveExercise ex, WorkoutSet s) async {
    final info = _ref.read(catalogProvider).value?[ex.row.exerciseId];
    final gym = _ref.read(gymEquipmentProvider).value;
    final LoadModel? model = info == null || gym == null
        ? null
        : gym.modelFor(info.id, gym.resolveType(info.id, kind: info.equipmentKind, type: loadTypeOf(info), assisted: isAssisted(info.id)));
    // The plates on the machine now: the loadouts the logger built up set by set, up to this one (follow-ups never move them).
    final upTo = [for (final x in ex.sets) if (!x.isFollowUp && x.weight > 0 && x.position <= s.position) x.id == s.id ? s.weight : x.weight];
    final Loadout? loaded = model == null || !model.plateBased || upTo.isEmpty ? null : model.chain(upTo).last?.to;
    final slots = decodeSlots(ex.row.programSlots);
    final program = slots.isEmpty ? null : await _ref.read(programProvider.future);
    final slotOk = program?.slot(slots.first)?.rir0AttemptFailure ?? true;
    return _repo.suggestMissedDrop(
      s,
      grid: _ref.read(exerciseGridProvider(ex.row.exerciseId)),
      model: model,
      loaded: loaded,
      exerciseRepMin: ex.row.repMin,
      failureAllowed: failureAllowed(exerciseName: ex.row.displayName ?? info?.name ?? '', slotAllowsFailure: slotOk),
    );
  }

  /// When the rest before [s] was skipped, if it was: the previous done set of the exercise is where that rest started.
  DateTime? skippedRestEnd(ActiveExercise ex, WorkoutSet s) {
    final before = ex.sets.where((x) => x.completed && x.completedAt != null && x.setType == null && x.position < s.position).lastOrNull;
    return before == null ? null : _ref.read(restTimerProvider).takeSkip(before.completedAt!);
  }

  /// Starts the rest that follows [s] ([restAfterSet]). Completing a set means the next one started: a rest still running from the one
  /// before is over (its Live Activity with it), whether or not this set starts a rest of its own.
  Future<void> startRest(ActiveSession session, ActiveExercise ex, WorkoutSet s, {DateTime? at}) {
    final timer = _ref.read(restTimerProvider);
    final seconds = restAfterSet(session, ex, s);
    return seconds == null ? timer.stop() : timer.start(seconds, preview: _preview(session, ex, s), setId: s.id, from: at);
  }

  /// The Live Activity's text: the exercise and set that come after this rest.
  RestPreview _preview(ActiveSession session, ActiveExercise ex, WorkoutSet done) {
    final catalog = _ref.read(catalogProvider).value ?? const {};
    String nameOf(ActiveExercise e) => e.row.displayName ?? catalog[e.row.exerciseId]?.name ?? e.row.exerciseId;
    final next = nextSetAfter(session, ex, done);
    return RestPreview(
      workoutName: session.session.name,
      exerciseName: next == null ? 'Workout' : nameOf(next.exercise),
      nextTarget: next == null ? 'Last set done. Finish when ready.' : nextLabel(next.exercise, next.set),
    );
  }
}
