import '../../../core/domain/units.dart';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/domain/training.dart';
import '../../library/domain/exercise_info.dart';
import '../../readiness/domain/readiness.dart';
import '../../recovery/domain/recovery.dart';
import '../../workout/data/history_repository.dart' show loggedSetFromRow;
import '../../workout/data/session_repository.dart';
import '../../workout/domain/drop_suggestions.dart' show suggestedDropTechnique;
import '../../workout/domain/set_kinds.dart';
import '../domain/companion.dart';
import '../domain/set_events.dart';
import '../rig/mascot_pose.dart';
import 'companion_controller.dart';

/// The logger's side of Spotter: turns what happens in a workout into [CompanionController.say] calls with real numbers.
/// Every call is fire-and-forget: logging never waits on Spotter.
class WorkoutSpotter {
  WorkoutSpotter(this.ref);
  final WidgetRef ref;

  CompanionController get _c => ref.read(companionProvider.notifier);

  String _name(ActiveExercise e, Map<String, ExerciseInfo> catalog) => e.row.displayName ?? catalog[e.row.exerciseId]?.name ?? e.row.exerciseId;

  /// Today's readiness and whether this workout's muscles are still fatigued.
  CompanionSituation situation(ActiveSession session, Map<String, ExerciseInfo> catalog, {int wins = 0}) {
    final r = ref.read(todayReadinessProvider);
    final rec = ref.read(recoveryProvider);
    final fatigued = rec != null && fatiguedPrimaries(rec, [for (final e in session.exercises) ?catalog[e.row.exerciseId]?.targets]).isNotEmpty;
    return CompanionSituation(readiness: r == null || r.calibrating ? null : r.band, fatigued: fatigued, wins: wins);
  }

  static String _band(ReadinessBand b) => b.name;

  /// The logger opened on [session]: greet once per workout.
  void workoutShown(ActiveSession session, Map<String, ExerciseInfo> catalog) {
    final first = _c.director.used.isEmpty && !_greeted.contains(session.session.id);
    _c.enterWorkout(session.session.id);
    if (!first || session.completedWorkingSets > 0) return;
    _greeted.add(session.session.id);
    final sit = situation(session, catalog);
    _c.say(CompanionEvent.workoutStart, situation: sit, values: {
      'routine': session.session.name,
      if (sit.readiness != null) 'readiness': _band(sit.readiness!),
      'exercises': '${session.exercises.length}',
    });
  }

  static final _greeted = <int>{};
  static final _announced = <String>{};

  /// [ex] became the exercise being worked on: before its first set, say what to beat (or how close the next rank is).
  void exerciseUp(ActiveSession session, ActiveExercise ex, Map<String, ExerciseInfo> catalog) {
    final working = ex.sets.where((s) => s.isWorkingSet).toList();
    if (working.isEmpty || working.first.completed) return;
    final key = '${session.session.id}:${ex.row.id}';
    if (!_announced.add(key)) return;
    final name = _name(ex, catalog);
    final sit = situation(session, catalog);
    final slot = 'set-${working.first.id}';
    final remaining = session.exercises.where((e) => e.sets.any((s) => s.isWorkingSet && !s.completed)).toList();
    if (remaining.length == 1 && session.exercises.length > 1 && remaining.single.row.id == ex.row.id) {
      _c.say(CompanionEvent.lastExercise, situation: sit, slot: slot, values: {'exercise': name});
      return;
    }
    // Rank within reach (not on a red day: no chasing ranks on a flat battery).
    if (sit.readiness != ReadinessBand.red) {
      final reps = _repsToRank(ex, working.first);
      if (reps != null) {
        final next = ref.read(exerciseRankStateProvider(ex.row.exerciseId)).nextLabel;
        if (next != null) {
          _c.say(CompanionEvent.rankWithinReach, situation: sit, slot: slot, values: {'exercise': name, 'reps': '$reps', 'nextRank': next});
          return;
        }
      }
    }
    final prev = _previous(ex, working.first);
    _c.say(CompanionEvent.firstSet, situation: sit, slot: slot, values: {
      'exercise': name,
      if (prev != null) 'lastWeight': formatKg(prev.weight),
      if (prev != null) 'lastReps': '${prev.reps}',
    });
  }

  int? _repsToRank(ActiveExercise ex, WorkoutSet next) {
    final st = ref.read(exerciseRankStateProvider(ex.row.exerciseId));
    if (st.hidden) return null;
    final planned = next.reps > 0 ? next.reps : (next.targetRepMin ?? ex.row.repMin);
    return repsFromNextRank(
      nextE1rm: st.nextE1rm,
      weight: next.weight,
      plannedReps: planned,
      rir: next.targetRir ?? ex.row.targetRir,
      bodyweight: st.bodyweight,
      bodyweightLoaded: st.standard?.bodyweightLoaded ?? false,
    );
  }

  /// The matching set of the last session of this exercise.
  LoggedSet? _previous(ActiveExercise ex, WorkoutSet s) {
    final history = ref.read(historyProvider).value;
    final last = history?.logsFor(ex.row.exerciseId).lastOrNull;
    if (last == null) return null;
    final same = [for (final x in ex.sets) if (x.kind == s.kind) x];
    final i = same.indexWhere((x) => x.id == s.id);
    final prev = [for (final x in last.sets) if (x.isWarmup == s.isWarmup && x.isDrop == (s.kind == SetKind.drop) && x.isMyo == (s.kind == SetKind.myo)) x];
    return i >= 0 && i < prev.length ? prev[i] : null;
  }

  /// A set was ticked ([row] read back after logging). [dropped]: a suggested drop was put under it.
  Future<void> setDone(ActiveSession session, ActiveExercise ex, WorkoutSet row, Map<String, ExerciseInfo> catalog, {required bool dropped}) async {
    final logged = loggedSetFromRow(row, repMin: ex.row.repMin, repMax: ex.row.repMax, rir: ex.row.targetRir);
    final st = ref.read(exerciseRankStateProvider(ex.row.exerciseId));
    final bw = (st.standard?.bodyweightLoaded ?? false) ? st.bodyweight : 0.0;
    // Best before this set: history plus this workout's earlier valid sets.
    var best = 0.0;
    for (final l in ref.read(historyProvider).value?.logsFor(ex.row.exerciseId) ?? const <ExerciseSessionLog>[]) {
      for (final s in l.workingSets) {
        if (s.isValidForRecords) best = math.max(best, s.e1rm(bodyweight: bw));
      }
    }
    for (final s in ex.sets) {
      if (s.id == row.id || !s.completed) continue;
      final l = loggedSetFromRow(s, repMin: ex.row.repMin, repMax: ex.row.repMax, rir: ex.row.targetRir);
      if (l.isValidForRecords) best = math.max(best, l.e1rm(bodyweight: bw));
    }
    final prev = _previous(ex, row);
    final events = setEvents(SetOutcome(set: logged, previous: prev, bestE1rm: best, bodyweight: bw));
    if (events.isEmpty) return;
    if (events.contains(CompanionEvent.pr)) record.value = row.id;
    if (events.contains(CompanionEvent.beatLastTime)) _beats.update(session.session.id, (v) => v + 1, ifAbsent: () => 1);
    final name = _name(ex, catalog);
    final sit = situation(session, catalog);
    final slot = 'set-${row.id}';
    for (final e in events) {
      if (e == CompanionEvent.missedMinimum && !dropped) {
        // No drop to point at (rest-and-repeat instead): the logger's own note says what to do.
        _c.setAmbient(MascotState.thinking);
        continue;
      }
      final values = <String, String>{
        'exercise': name,
        'weight': formatKg(logged.weight),
        'reps': '${logged.reps}',
        if (prev != null) 'lastWeight': formatKg(prev.weight),
        if (prev != null) 'lastReps': '${prev.reps}',
        if (e == CompanionEvent.pr) 'prLabel': '${formatKg(logged.e1rm(bodyweight: bw).roundToDouble())} $unitLabel one-rep max',
        if (logged.targetMin != null) 'minReps': '${logged.targetMin}',
        if (e == CompanionEvent.missedMinimum) ...await _dropValues(row),
      };
      final said = await _c.say(e, situation: sit, slot: slot, values: values);
      if (said != null) return;
    }
  }

  Future<Map<String, String>> _dropValues(WorkoutSet row) async {
    final active = await ref.read(sessionRepositoryProvider).loadActive();
    final drop = active?.exercises.expand((e) => e.sets).where((s) => s.technique == suggestedDropTechnique && !s.completed && s.position > row.position && s.sessionExerciseId == row.sessionExerciseId).firstOrNull;
    return drop == null || drop.weight <= 0 ? const {} : {'dropWeight': formatKg(drop.weight)};
  }

  static final _beats = <int, int>{};

  /// The set that just broke a record, for the burst at its check.
  static final record = ValueNotifier<int?>(null);

  /// Sets that beat last time in workout [sessionId] (for the finish line).
  static int beatsIn(int sessionId) => _beats[sessionId] ?? 0;

  /// Rest phases, from the logger's rest clock.
  void rest(RestPhase phase, ActiveSession session, Map<String, ExerciseInfo> catalog, {required int seconds, String? next, int? nextSetId}) {
    final sit = situation(session, catalog);
    final values = {'seconds': '$seconds', 'next': ?next};
    switch (phase) {
      case RestPhase.start:
        _c.say(CompanionEvent.restStart, situation: sit, values: values);
      case RestPhase.thirtyLeft:
        _c.say(CompanionEvent.rest30s, situation: sit, values: values);
      case RestPhase.ending:
        if (next != null) _c.say(CompanionEvent.restNext, situation: sit, values: values, slot: nextSetId == null ? null : 'set-$nextSetId');
    }
  }
}

enum RestPhase { start, thirtyLeft, ending }
