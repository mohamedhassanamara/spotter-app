import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../../core/domain/training.dart';
import '../../../core/settings/app_settings.dart';
import '../../library/domain/exercise_info.dart';
import '../../library/domain/name_resolver.dart';
import '../../program/data/program_repository.dart';
import '../../program/domain/program.dart';
import '../domain/set_targets.dart';

class RoutineWithExercises {
  const RoutineWithExercises(this.routine, this.exercises);
  final Routine routine;
  final List<RoutineExercise> exercises;
}

class RoutineRepository {
  RoutineRepository(this._db);
  final AppDatabase _db;

  /// Routines with their exercises; re-emits when either table changes.
  Stream<List<RoutineWithExercises>> watchRoutines() {
    final q = _db.select(_db.routines).join([
      leftOuterJoin(_db.routineExercises, _db.routineExercises.routineId.equalsExp(_db.routines.id)),
    ])
      ..orderBy([
        OrderingTerm.asc(_db.routines.position),
        OrderingTerm.asc(_db.routines.id),
        OrderingTerm.asc(_db.routineExercises.position),
      ]);
    return q.watch().map((rows) {
      final byId = <int, RoutineWithExercises>{};
      for (final row in rows) {
        final r = row.readTable(_db.routines);
        final entry = byId.putIfAbsent(r.id, () => RoutineWithExercises(r, []));
        final e = row.readTableOrNull(_db.routineExercises);
        if (e != null) entry.exercises.add(e);
      }
      return byId.values.toList();
    });
  }

  Stream<RoutineWithExercises?> watchRoutine(int id) =>
      watchRoutines().map((all) => all.where((r) => r.routine.id == id).firstOrNull);

  Future<int> create(String name, {DateTime? now}) async {
    final count = await _db.routines.count().getSingle();
    return _db.into(_db.routines).insert(RoutinesCompanion.insert(
          name: name.trim().isEmpty ? 'New routine' : name.trim(),
          position: Value(count),
          createdAt: now ?? DateTime.now(),
        ));
  }

  Future<void> rename(int id, String name) =>
      (_db.update(_db.routines)..where((t) => t.id.equals(id))).write(RoutinesCompanion(name: Value(name.trim())));

  Future<void> delete(int id) => _db.transaction(() async {
        await (_db.delete(_db.routineExercises)..where((t) => t.routineId.equals(id))).go();
        await (_db.delete(_db.routines)..where((t) => t.id.equals(id))).go();
      });

  Future<int> addExercise(int routineId, ExerciseInfo exercise, SettingsModel settings) async {
    final existing = await (_db.select(_db.routineExercises)..where((t) => t.routineId.equals(routineId))).get();
    final range = exercise.defaultRange(compound: settings.compoundRange, isolation: settings.isolationRange);
    return _db.into(_db.routineExercises).insert(RoutineExercisesCompanion.insert(
          routineId: routineId,
          exerciseId: exercise.id,
          position: existing.fold(-1, (int m, e) => e.position > m ? e.position : m) + 1,
          repMin: range.min,
          repMax: range.max,
          targetSets: 3,
          restSeconds: exercise.isCompound ? settings.defaultRestCompound : settings.defaultRestIsolation,
          targetRir: Value(settings.defaultRir),
        ));
  }

  Future<void> updateExercise(int id, {RepRange? range, int? targetSets, int? restSeconds, int? targetRir, int? warmupSets}) =>
      (_db.update(_db.routineExercises)..where((t) => t.id.equals(id))).write(RoutineExercisesCompanion(
        repMin: range == null ? const Value.absent() : Value(range.min),
        repMax: range == null ? const Value.absent() : Value(range.max),
        targetSets: targetSets == null ? const Value.absent() : Value(targetSets),
        restSeconds: restSeconds == null ? const Value.absent() : Value(restSeconds),
        targetRir: targetRir == null ? const Value.absent() : Value(targetRir),
        warmupSets: warmupSets == null ? const Value.absent() : Value(warmupSets),
      ));

  /// Program rows: a personal rep range, set count or rest on top of the program's prescription.
  Future<void> setProgramOverrides(int id, {RepRange? range, int? targetSets, int? restSeconds}) =>
      (_db.update(_db.routineExercises)..where((t) => t.id.equals(id))).write(RoutineExercisesCompanion(
        overrideRepMin: range == null ? const Value.absent() : Value(range.min),
        overrideRepMax: range == null ? const Value.absent() : Value(range.max),
        targetSets: targetSets == null ? const Value.absent() : Value(targetSets),
        restSeconds: restSeconds == null ? const Value.absent() : Value(restSeconds),
      ));

  /// What each working set asks for. All alike on a plain row: the one range says it. A row that came from a program keeps its sets
  /// written out, so they win over the slots.
  Future<void> setTargets(RoutineExercise row, List<PlannedSet> sets, {int? warmups}) {
    assert(sets.isNotEmpty);
    final alike = sets.toSet().length == 1 && row.programSlots == null;
    final first = sets.first;
    return (_db.update(_db.routineExercises)..where((t) => t.id.equals(row.id))).write(RoutineExercisesCompanion(
      setTargets: Value(alike ? null : PlannedSet.encodeAll(sets)),
      targetSets: Value(sets.length),
      repMin: Value(first.min),
      repMax: Value(first.max),
      targetRir: Value(first.rir),
      warmupSets: warmups == null ? const Value.absent() : Value(warmups),
      overrideRepMin: const Value(null),
      overrideRepMax: const Value(null),
    ));
  }

  /// The exercises that may stand in for the row's own, best first.
  Future<void> setAlternatives(RoutineExercise row, List<String> ids) => (_db.update(_db.routineExercises)..where((t) => t.id.equals(row.id)))
      .write(RoutineExercisesCompanion(// (None at all is an answer too, for a row whose program would offer some.)
          alternatives: Value(ids.isEmpty && row.programSlots != null ? '[]' : encodeAlternatives([for (final id in {...ids}) if (id != row.exerciseId) id]))));

  /// "Reset to program": working sets from the program slots, the slot's rest, no rep-range override.
  Future<void> resetToProgram(RoutineExercise row, Program program) {
    final slots = [for (final id in decodeSlots(row.programSlots)) ?program.slot(id)];
    if (slots.isEmpty) return Future.value();
    return (_db.update(_db.routineExercises)..where((t) => t.id.equals(row.id))).write(RoutineExercisesCompanion(
      targetSets: Value(slots.fold(0, (n, s) => n + s.workingSets)),
      restSeconds: Value(slots.first.rest?.maxSeconds ?? 0),
      repMin: Value(slots.first.repRange.min),
      repMax: Value(slots.first.repRange.max),
      overrideRepMin: const Value(null),
      overrideRepMax: const Value(null),
      setTargets: const Value(null),
      warmupSets: const Value(null),
    ));
  }

  /// Swaps the exercise of a routine row for [info], keeping its slot: position, sets, reps, rest, RIR, superset and program slots.
  /// A program row whose slot lists [info] (or names it) is a "substitution" (or the program's own); anything else is the owner's "swap".
  /// One of its replacements trades places with it: what was the main exercise becomes a replacement.
  /// Past sessions are untouched; the next workout started from the routine uses the new exercise.
  Future<void> replaceExercise(RoutineExercise row, ExerciseInfo info, {Program? program, Iterable<ExerciseInfo>? catalog}) {
    final slots = decodeSlots(row.programSlots);
    var relation = row.programRelation;
    var base = RepRange(row.repMin, row.repMax);
    if (slots.isNotEmpty && program != null) {
      final slot = program.slot(slots.first);
      if (slot != null) {
        relation = isOneOf([slot.exercise], info, catalog: catalog)
            ? 'program'
            : isOneOf(slot.substitutions, info, catalog: catalog)
                ? 'substitution'
                : 'swap';
        base = slot.repRange; // the program's prescription for the slot
      }
    }
    final hasOverride = row.overrideRepMin != null && row.overrideRepMax != null;
    return (_db.update(_db.routineExercises)..where((t) => t.id.equals(row.id))).write(RoutineExercisesCompanion(
      exerciseId: Value(info.id),
      displayName: Value(info.name),
      alternatives: Value(encodeAlternatives([for (final id in decodeAlternatives(row.alternatives)) id == info.id ? row.exerciseId : id])),
      programRelation: Value(relation),
      repMin: hasOverride || slots.isEmpty || row.setTargets != null ? const Value.absent() : Value(base.min),
      repMax: hasOverride || slots.isEmpty || row.setTargets != null ? const Value.absent() : Value(base.max),
    ));
  }

  /// Routine editor link button: [next] joins [row]'s superset (a new one when [row] has none), or
  /// leaves it when they're already together. A group left with one exercise dissolves.
  Future<void> toggleSupersetWithNext(RoutineExercise row, RoutineExercise next, List<RoutineExercise> all) => _db.transaction(() async {
        final together = row.supersetGroup != null && row.supersetGroup == next.supersetGroup;
        Future<void> setGroup(int id, int? g) =>
            (_db.update(_db.routineExercises)..where((t) => t.id.equals(id))).write(RoutineExercisesCompanion(supersetGroup: Value(g)));
        if (together) {
          // Split the group at this link: rows after it get their own group.
          final members = all.where((r) => r.supersetGroup == row.supersetGroup).toList();
          final after = members.skipWhile((r) => r.id != next.id).toList();
          final before = members.takeWhile((r) => r.id != next.id).toList();
          for (final r in after) {
            await setGroup(r.id, after.length > 1 ? after.first.id : null);
          }
          if (before.length == 1) await setGroup(before.single.id, null);
          return;
        }
        final g = row.supersetGroup ?? row.id;
        await setGroup(row.id, g);
        // Merge next's whole group in.
        final nextMembers = next.supersetGroup == null ? [next] : all.where((r) => r.supersetGroup == next.supersetGroup).toList();
        for (final r in nextMembers) {
          await setGroup(r.id, g);
        }
      });

  Future<void> removeExercise(int id) => (_db.delete(_db.routineExercises)..where((t) => t.id.equals(id))).go();

  /// Undo of [removeExercise]: the row as it was, in its old place.
  Future<void> restoreExercise(RoutineExercise row) => _db.transaction(() async {
        // Its place is still free, unless something was moved or added since.
        final taken = await (_db.select(_db.routineExercises)..where((t) => t.routineId.equals(row.routineId) & t.position.equals(row.position))).get();
        if (taken.isNotEmpty) {
          await _db.customUpdate('UPDATE routine_exercises SET position = position + 1 WHERE routine_id = ? AND position >= ?',
              variables: [Variable.withInt(row.routineId), Variable.withInt(row.position)], updates: {_db.routineExercises});
        }
        await _db.into(_db.routineExercises).insert(row, mode: InsertMode.insertOrReplace);
      });

  /// Persists a new order given the routine exercise ids in display order.
  Future<void> reorder(List<int> orderedIds) => _db.transaction(() async {
        for (var i = 0; i < orderedIds.length; i++) {
          await (_db.update(_db.routineExercises)..where((t) => t.id.equals(orderedIds[i])))
              .write(RoutineExercisesCompanion(position: Value(i)));
        }
      });

  Future<void> reorderRoutines(List<int> orderedIds) => _db.transaction(() async {
        for (var i = 0; i < orderedIds.length; i++) {
          await (_db.update(_db.routines)..where((t) => t.id.equals(orderedIds[i]))).write(RoutinesCompanion(position: Value(i)));
        }
      });
}
