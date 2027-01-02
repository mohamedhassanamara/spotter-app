import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../watch/domain/watch_protocol.dart' show HeartRecord;
import '../../store/data/credits_repository.dart';
import '../../../core/domain/equipment.dart';
import '../../../core/domain/history.dart';
import '../../../core/domain/muscles.dart';
import '../../../core/domain/training.dart';
import '../../library/domain/exercise_info.dart';
import '../domain/set_kinds.dart';

LoggedSet loggedSetFromRow(WorkoutSet s, {int? repMin, int? repMax, int? rir}) => LoggedSet(
      weight: s.weight,
      reps: s.reps,
      rpe: s.rpe,
      isWarmup: s.isWarmup,
      isOverride: s.isOverride,
      suggestedWeight: s.suggestedWeight,
      completed: s.completed,
      isDrop: s.setType == 'drop',
      isMyo: s.setType == 'myo',
      isHold: s.setType == 'hold',
      partials: s.partials,
      targetMin: s.targetRepMin ?? repMin,
      targetMax: s.targetRepMax ?? repMax,
      targetRir: s.targetRir ?? rir,
      slotRir: s.targetRir,
      fullWeight: s.fullWeight,
      fullReps: s.fullReps,
      fullRir: s.fullRir,
    );

/// Loads finished sessions into the pure [TrainingHistory] model.
class HistoryRepository {
  HistoryRepository(this._db);
  final AppDatabase _db;

  /// Emits whenever sessions change (finish, delete); set edits inside the active session don't
  /// touch the sessions table, so the history isn't rebuilt on every rep.
  Stream<void> watchFinishedChanges() =>
      _db.tableUpdates(TableUpdateQuery.onTable(_db.sessions)).map((_) {}).asBroadcastStream();

  Future<TrainingHistory> load(Map<String, ExerciseInfo> catalog, {int? excludeSessionId}) async {
    final sessions = await (_db.select(_db.sessions)
          ..where((t) => t.status.equals('finished'))
          ..orderBy([(t) => OrderingTerm.asc(t.startedAt)]))
        .get();
    if (sessions.isEmpty) return TrainingHistory.empty;
    final ids = sessions.map((s) => s.id).where((id) => id != excludeSessionId).toList();
    return TrainingHistory(await _build(sessions.where((s) => ids.contains(s.id)).toList(), catalog));
  }

  Future<HistSession?> loadSession(int id, Map<String, ExerciseInfo> catalog) async {
    final s = await (_db.select(_db.sessions)..where((t) => t.id.equals(id))).getSingleOrNull();
    if (s == null) return null;
    return (await _build([s], catalog)).single;
  }

  Future<List<HistSession>> _build(List<Session> sessions, Map<String, ExerciseInfo> catalog) async {
    if (sessions.isEmpty) return const [];
    final ids = sessions.map((s) => s.id).toList();
    final exRows = await (_db.select(_db.sessionExercises)
          ..where((t) => t.sessionId.isIn(ids))
          ..orderBy([(t) => OrderingTerm.asc(t.position)]))
        .get();
    final exIds = exRows.map((e) => e.id).toList();
    final setRows = exIds.isEmpty
        ? <WorkoutSet>[]
        : await (_db.select(_db.workoutSets)
              ..where((t) => t.sessionExerciseId.isIn(exIds))
              ..orderBy([(t) => OrderingTerm.asc(t.position)]))
            .get();
    final setsByEx = <int, List<WorkoutSet>>{};
    for (final s in setRows) {
      (setsByEx[s.sessionExerciseId] ??= []).add(s);
    }
    final exBySession = <int, List<SessionExercise>>{};
    for (final e in exRows) {
      (exBySession[e.sessionId] ??= []).add(e);
    }
    return [
      for (final s in sessions)
        HistSession(
          id: s.id,
          name: s.name,
          routineId: s.routineId,
          startedAt: s.startedAt,
          endedAt: s.endedAt,
          notes: s.notes,
          readinessScore: s.readinessScore,
          readinessBand: s.readinessBand,
          xpEarned: s.xpEarned,
          imported: !const {'app', 'watch', 'logged'}.contains(s.source),
          source: s.source,
          exercises: [
            for (final e in exBySession[s.id] ?? const <SessionExercise>[])
              HistExercise(
                id: e.id,
                exerciseId: e.exerciseId,
                name: e.displayName ?? catalog[e.exerciseId]?.name ?? e.exerciseId,
                targets: catalog[e.exerciseId]?.targets ?? MuscleTargets.empty,
                equipment: catalog[e.exerciseId]?.equipmentKind ?? EquipmentKind.other,
                range: RepRange(e.repMin, e.repMax),
                targetSets: e.targetSets,
                suggestionKind: SuggestionKind.fromName(e.suggestionKind),
                techniqueDay: _isTechniqueDay(e),
                suggestedWeight: e.suggestedWeight,
                suggestedReps: e.suggestedReps,
                notes: e.notes,
                sets: _histSets(e, setsByEx[e.id] ?? const <WorkoutSet>[]),
              ),
          ],
        ),
    ];
  }

  /// The sets of [e] in order. A follow-up (drop, myo, hold) carries no range of its own: it belongs to the slot of the working set
  /// above it, so the drop after a 1×20 back-off set is read with that slot (the big-jump readiness credit needs it).
  static List<HistSet> _histSets(SessionExercise e, List<WorkoutSet> rows) {
    RepRange? above;
    return [
      for (final w in rows)
        () {
          final own = w.targetRepMin == null || w.targetRepMax == null ? null : RepRange(w.targetRepMin!, w.targetRepMax!);
          if (!w.isFollowUp) above = own;
          return HistSet(
            id: w.id,
            set: loggedSetFromRow(w, repMin: e.repMin, repMax: e.repMax, rir: e.targetRir),
            completedAt: w.completedAt,
            overrideReason: w.overrideReason,
            targetRange: own ?? (w.isFollowUp ? above : null),
          );
        }(),
    ];
  }

  static bool _isTechniqueDay(SessionExercise e) {
    final raw = e.suggestionJson;
    if (raw == null) return false;
    return (jsonDecode(raw) as Map<String, dynamic>)['technique'] == true;
  }

  /// Setting written the first time a build with the keypad-save fix starts: sessions that began before
  /// it may hold suggestion values where numbers were typed (see [suspectSetIds]).
  static const savedValuesFixedAtKey = 'saved_values_fixed_at';

  static Future<void> markSavedValuesFixed(AppDatabase db, DateTime now) async {
    if (await db.getSetting(savedValuesFixedAtKey) == null) await db.putSetting(savedValuesFixedAtKey, now.toIso8601String());
  }

  Future<DateTime?> savedValuesFixedAt() async {
    final raw = await _db.getSetting(savedValuesFixedAtKey);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  /// Completed working sets of [sessionId] whose saved numbers are exactly the suggestion, which is what a
  /// typed edit that was lost at ✓ looks like (an untouched ✓ looks the same, so these are candidates
  /// to eyeball, not proof).
  Future<Set<int>> suspectSetIds(int sessionId) async {
    final rows = await _db.customSelect(
      'SELECT ws.id AS id FROM workout_sets ws JOIN session_exercises se ON se.id = ws.session_exercise_id '
      'WHERE se.session_id = ? AND ws.completed = 1 AND ws.is_warmup = 0 AND ws.set_type IS NULL '
      'AND ws.suggested_weight IS NOT NULL AND ws.suggested_reps IS NOT NULL '
      'AND ABS(ws.weight - ws.suggested_weight) < 0.001 AND ws.reps = ws.suggested_reps',
      variables: [Variable.withInt(sessionId)],
    ).get();
    return {for (final r in rows) r.read<int>('id')};
  }

  /// Corrects a saved set (the history screen's tap-to-edit). Touches the session row so the history
  /// providers reload.
  Future<void> correctSet(int setId, {required double weight, required int reps}) => _db.transaction(() async {
        await (_db.update(_db.workoutSets)..where((t) => t.id.equals(setId))).write(WorkoutSetsCompanion(weight: Value(weight), reps: Value(reps)));
        await _db.customUpdate(
          'UPDATE sessions SET notes = notes WHERE id = (SELECT se.session_id FROM workout_sets ws '
          'JOIN session_exercises se ON se.id = ws.session_exercise_id WHERE ws.id = ?)',
          variables: [Variable.withInt(setId)],
          updates: {_db.sessions},
        );
      });

  /// Deletes a workout. Its credits leave the wallet through reversal rows (the ledger is never edited).
  Future<void> deleteSession(int id, {DateTime? now}) => _db.transaction(() async {
        await CreditsRepository(_db).reverseSession(id, at: now ?? DateTime.now());
        final exIds = (await (_db.select(_db.sessionExercises)..where((t) => t.sessionId.equals(id))).get()).map((e) => e.id);
        await (_db.delete(_db.workoutSets)..where((t) => t.sessionExerciseId.isIn(exIds))).go();
        await (_db.delete(_db.sessionExercises)..where((t) => t.sessionId.equals(id))).go();
        await (_db.delete(_db.xpEvents)..where((t) => t.sessionId.equals(id))).go();
        await (_db.delete(_db.sessions)..where((t) => t.id.equals(id))).go();
        await _db.deleteSetting(HeartRecord.key(id));
      });
}
