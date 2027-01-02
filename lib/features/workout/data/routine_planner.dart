import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/domain/training.dart';
import '../../coach/data/coach_context.dart';
import '../../coach/domain/suggestion_engine.dart' show Suggestion;
import '../../library/domain/exercise_info.dart';
import '../../program/data/program_repository.dart';
import '../../program/domain/program.dart';
import '../domain/set_targets.dart';

/// The plan the phone would make for a routine if you started it now (suggested weight and reps, program warm-ups, rest, effort target, PREV from
/// your last session), without writing anything: used to prefill a workout logged afterwards.
class RoutinePlanner {
  RoutinePlanner(this._ref);
  final Ref _ref;

  static double _q(double v) => (v * 100).roundToDouble() / 100;

  /// The phone's own plan for a routine, exercise by exercise (the same maps the snapshot carries): used to prefill a workout logged afterwards.
  Future<List<Map<String, Object?>>> planRoutine(int routineId) async {
    final routines = await _ref.read(routinesProvider.future);
    final r = routines.where((x) => x.routine.id == routineId).firstOrNull;
    if (r == null) return const [];
    final catalog = await _ref.read(catalogProvider.future);
    final program = await _ref.read(programProvider.future);
    final coach = await _ref.read(coachContextBuilderProvider)();
    final out = <Map<String, Object?>>[];
    for (final re in r.exercises) {
      final info = catalog[re.exerciseId];
      if (info != null) out.add(_exercise(re, info, coach, program, firstOfDay: out.isEmpty));
    }
    return out;
  }

  /// A plan for an exercise that is not in a routine: three sets at the coach's suggestion for the default range.
  Future<Map<String, Object?>> planAdhoc(ExerciseInfo info) async {
    final coach = await _ref.read(coachContextBuilderProvider)();
    final settings = _ref.read(currentSettingsProvider);
    final range = info.defaultRange(compound: settings.compoundRange, isolation: settings.isolationRange);
    final s = coach.suggest(info, range, 3, settings.defaultRir);
    return {
      'id': null,
      'exerciseId': info.id,
      'name': info.name,
      'repMin': range.min,
      'repMax': range.max,
      'rest': info.isCompound ? settings.defaultRestCompound : settings.defaultRestIsolation,
      'rir': settings.defaultRir,
      'warmups': <Map<String, Object?>>[],
      'sets': [for (var i = 0; i < s.sets; i++) {'w': _q(s.weight), 'r': s.reps, 'min': range.min, 'max': range.max, 'rir': settings.defaultRir}],
      'prev': <Map<String, Object?>>[],
    };
  }

  /// Set [i] of [s]: on a lighter day each has its own weight.
  (double, int) _setOf(Suggestion s, int i) {
    if (s.lighterDay == null || i >= s.setTargets.length) return (s.weight, s.reps);
    return (s.setTargets[i].weight, s.setTargets[i].reps);
  }

  Map<String, Object?> _exercise(RoutineExercise re, ExerciseInfo info, CoachContext coach, Program program, {required bool firstOfDay}) {
    final slots = decodeSlots(re.programSlots);
    final override = re.overrideRepMin != null && re.overrideRepMax != null ? RepRange(re.overrideRepMin!, re.overrideRepMax!) : null;
    final warmups = <Map<String, Object?>>[];
    final sets = <Map<String, Object?>>[];
    String headline;
    var rampUp = false;
    var repMin = override?.min ?? re.repMin, repMax = override?.max ?? re.repMax, rir = re.targetRir;

    final own = PlannedSet.decodeAll(re.setTargets);
    if (own != null || slots.any((id) => program.slot(id) != null)) {
      final prescriptions = own != null ? prescriptionsOf(own) : [
        for (final p in prescribeSets(program: program, slotIds: slots, sets: re.targetSets)) override == null ? p : p.withRange(override),
      ];
      final groups = <List<SetPrescription>>[];
      for (final p in prescriptions) {
        if (groups.isEmpty || groups.last.first.slotId != p.slotId) groups.add([]);
        groups.last.add(p);
      }
      if (groups.isNotEmpty) {
        final suggestions = [
          for (var g = 0; g < groups.length; g++) coach.suggest(info, groups[g].first.repRange, groups[g].length, groups[g].first.targetRir ?? 0, earlierToday: g),
        ];
        final main = suggestions.first;
        final firstRange = groups.first.first.repRange, firstSlot = own != null ? null : program.slot(groups.first.first.slotId);
        headline = main.headline;
        rampUp = main.rampUp;
        repMin = firstRange.min;
        repMax = firstRange.max;
        rir = groups.first.first.targetRir ?? 0;
        if (!main.rampUp) {
          final count = firstSlot == null ? re.warmupSets ?? 0 : warmupCountFor(firstSlot, firstOfDay: firstOfDay, compound: info.isCompound);
          for (final w in warmupSets(program: program, count: count, workingWeight: main.weight, increment: coach.increments.of(info.equipmentKind))) {
            warmups.add({'w': _q(main.weight > 0 ? coach.gridFor(info).snap(w.weight) : w.weight), 'r': w.reps});
          }
        }
        for (var g = 0; g < groups.length; g++) {
          for (final (i, p) in groups[g].indexed) {
            final t = _setOf(suggestions[g], i);
            sets.add({'w': _q(t.$1), 'r': t.$2, 'min': p.repRange.min, 'max': p.repRange.max, if (p.targetRir != null) 'rir': p.targetRir});
          }
        }
      } else {
        headline = '';
      }
    } else {
      final s = coach.suggest(info, RepRange(repMin, repMax), re.targetSets, re.targetRir);
      headline = s.headline;
      rampUp = s.rampUp;
      for (var i = 0; i < s.sets; i++) {
        final t = _setOf(s, i);
        sets.add({'w': _q(t.$1), 'r': t.$2, 'min': repMin, 'max': repMax, 'rir': re.targetRir});
      }
    }

    // PREV: the working sets of the last session that had any.
    final logs = coach.history.logsFor(info.id).where((l) => l.hasWorkingSets).toList();
    final prev = <Map<String, Object?>>[];
    if (logs.isNotEmpty) {
      final last = logs.reduce((a, b) => a.date.isAfter(b.date) ? a : b);
      for (final s in last.workingSets.take(8)) {
        prev.add({'w': _q(s.weight), 'r': s.reps, if (s.rpe != null) 'rpe': s.rpe});
      }
    }

    final grid = coach.gridFor(info);
    final top = [for (final s in sets) (s['w'] as double)].followedBy([for (final p in prev) (p['w'] as double)]).fold<double>(0, math.max);
    final cap = math.max(60.0, top * 2 + 20);
    final values = [for (final v in grid.values) if (v <= cap) _q(v)];
    final type = coach.gym.typeFor(info.id, loadTypeOf(info));
    return {
      'id': re.id,
      'exerciseId': info.id,
      'name': re.displayName ?? info.name,
      'loadType': type.name,
      'grid': {'values': values, if (grid.maxLoad != null) 'max': grid.maxLoad},
      'repMin': repMin,
      'repMax': repMax,
      'rest': re.restSeconds,
      'rir': rir,
      if (re.supersetGroup != null) 'superset': re.supersetGroup,
      'headline': headline,
      'rampUp': rampUp,
      'warmups': warmups,
      'sets': sets,
      'prev': prev,
    };
  }
}

final routinePlannerProvider = Provider((ref) => RoutinePlanner(ref));
