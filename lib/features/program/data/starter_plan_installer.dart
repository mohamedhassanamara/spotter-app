import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../workout/domain/set_targets.dart';
import '../domain/starter_plans.dart';

/// Turns a [StarterPlan] into ordinary routines, after the ones that exist. Nothing is replaced.
class StarterPlanInstaller {
  StarterPlanInstaller(this._db);
  final AppDatabase _db;

  /// Settings key: the plan chosen at the start (its id).
  static const chosenKey = 'starter_plan';

  /// Returns the ids of the new routines, in order.
  Future<List<int>> install(StarterPlan plan, {required DateTime now, int targetRir = 2}) => _db.transaction(() async {
        final known = {for (final e in await _db.select(_db.exercises).get()) e.id};
        var position = await _db.routines.count().getSingle();
        final ids = <int>[];
        for (final day in plan.days) {
          final id = await _db.into(_db.routines).insert(RoutinesCompanion.insert(name: day.name, position: Value(position++), createdAt: now));
          ids.add(id);
          var i = 0;
          for (final e in day.exercises) {
            if (!known.contains(e.id)) continue;
            await _db.into(_db.routineExercises).insert(RoutineExercisesCompanion.insert(
                  routineId: id,
                  exerciseId: e.id,
                  position: i++,
                  repMin: e.min,
                  repMax: e.max,
                  targetSets: e.sets,
                  restSeconds: e.rest,
                  targetRir: Value(targetRir),
                  displayName: Value(e.name),
                  warmupSets: Value(day.warmupsOf(e)),
                  alternatives: Value(encodeAlternatives([for (final id in plan.replacementsFor(day, e)) if (known.contains(id)) id])),
                ));
          }
        }
        await _db.putSetting(chosenKey, plan.id);
        return ids;
      });
}
