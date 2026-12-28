import 'dart:math';

import '../../../core/domain/equipment.dart';
import '../../../core/domain/muscles.dart';
import 'exercise_filter.dart';
import 'exercise_info.dart';
import 'v2/library_meta.dart';

/// Exercises that could stand in for [of] when its machine is taken: the same muscles in the same proportions, the same kind of movement,
/// other equipment first, and the ones already in use ([known]) before exotic ones.
List<ExerciseInfo> similarExercises(ExerciseInfo of, Iterable<ExerciseInfo> all, {Set<String> known = const {}, Set<String> exclude = const {}, int limit = 8}) {
  final mine = of.targets.weights;
  if (mine.isEmpty) return const [];
  double alike(Map<Muscle, double> other) {
    var dot = 0.0, a = 0.0, b = 0.0;
    for (final m in {...mine.keys, ...other.keys}) {
      final x = mine[m] ?? 0, y = other[m] ?? 0;
      dot += x * y;
      a += x * x;
      b += y * y;
    }
    return a == 0 || b == 0 ? 0 : dot / sqrt(a * b);
  }

  final gear = equipmentLabelOf(of);
  final scored = <(double, ExerciseInfo)>[];
  for (final e in all) {
    if (e.id == of.id || exclude.contains(e.id) || !(e.isCustom || (LibraryMeta.of(e.id)?.listed ?? true))) continue;
    final same = alike(e.targets.weights);
    if (same < 0.75 || (of.mechanic != null && e.mechanic != null && e.mechanic != of.mechanic)) continue;
    scored.add((
      same +
          (equipmentLabelOf(e) == gear ? 0 : 0.08) +
          (known.contains(e.id) || e.isFavorite ? 0.12 : 0) +
          // The ones with a name for an id are the common lifts.
          (e.id.startsWith('edbv1_') ? 0 : 0.1) -
          // A weighted exercise for a weighted one; the plainest name for the plainest variant.
          (e.equipmentKind == EquipmentKind.bodyweight && of.equipmentKind != EquipmentKind.bodyweight ? 0.12 : 0) -
          0.015 * e.name.split(' ').length,
      e,
    ));
  }
  scored.sort((a, b) {
    final c = b.$1.compareTo(a.$1);
    return c != 0 ? c : a.$2.name.compareTo(b.$2.name);
  });
  return [for (final (_, e) in scored.take(limit)) e];
}
