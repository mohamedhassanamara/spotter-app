import '../../../core/domain/muscles.dart';
import 'exercise_aliases.dart';
import 'exercise_info.dart';
import 'v2/library_meta.dart';

/// The equipment label the library filters by: the v2 gear (Barbell, Machine, Smith Machine, EZ-Bar…; "Bodyweight" for none),
/// and for custom exercises the same labels from their equipment.
String equipmentLabelOf(ExerciseInfo e) {
  final item = e.isCustom ? null : LibraryMeta.of(e.id);
  if (item != null) return item.gear.isEmpty ? 'Bodyweight' : item.gear;
  return switch ((e.equipment ?? '').toLowerCase()) {
    'barbell' => 'Barbell',
    'dumbbell' => 'Dumbbell',
    'cable' => 'Cable',
    'machine' => 'Machine',
    'e-z curl bar' => 'EZ-Bar',
    'kettlebells' => 'Kettlebell',
    'bands' => 'Band',
    'medicine ball' => 'Medicine Ball',
    'exercise ball' => 'Stability Ball',
    'foam roll' => 'Foam Roll',
    'body only' || '' => 'Bodyweight',
    _ => 'Other',
  };
}

/// Library search and filters.
class ExerciseFilter {
  const ExerciseFilter({this.query = '', this.muscle, this.equipment, this.favoritesOnly = false, this.inRoutinesOnly = false});

  final String query;

  /// One of the 20 muscles: exercises that train it (primary or secondary).
  final Muscle? muscle;

  /// An equipment label ([equipmentLabelOf]).
  final String? equipment;
  final bool favoritesOnly;

  /// Only exercises in my routines.
  final bool inRoutinesOnly;

  bool get isActive => query.isNotEmpty || muscle != null || equipment != null || favoritesOnly || inRoutinesOnly;

  ExerciseFilter copyWith({String? query, Muscle? Function()? muscle, String? Function()? equipment, bool? favoritesOnly, bool? inRoutinesOnly}) =>
      ExerciseFilter(
        query: query ?? this.query,
        muscle: muscle != null ? muscle() : this.muscle,
        equipment: equipment != null ? equipment() : this.equipment,
        favoritesOnly: favoritesOnly ?? this.favoritesOnly,
        inRoutinesOnly: inRoutinesOnly ?? this.inRoutinesOnly,
      );

  /// [aliases]: other names of each exercise (see [buildAliases]); a search also matches those. [routineIds]: my routines' exercises.
  bool matches(ExerciseInfo e, {Map<String, Set<String>> aliases = const {}, Set<String> routineIds = const {}}) {
    if (favoritesOnly && !e.isFavorite) return false;
    if (inRoutinesOnly && !routineIds.contains(e.id)) return false;
    if (muscle != null && (e.targets.weights[muscle] ?? 0) <= 0) return false;
    if (equipment != null && equipmentLabelOf(e) != equipment) return false;
    if (query.isNotEmpty && searchTokens(query).isNotEmpty) {
      // Each name on its own (a word of one name never combines with a word of another):
      // "high to low", "high-to-low" and "hightolow" all find "High-to-Low Cable Fly".
      if (![e.name, ...?aliases[e.id]].any((n) => searchMatches(n, query))) return false;
    }
    return true;
  }

  /// The other name that made [e] match the search, when its own name did not ("High-to-Low Cable Fly" for Cable Crossover).
  String? matchedAlias(ExerciseInfo e, Map<String, Set<String>> aliases) {
    if (searchTokens(query).isEmpty || searchMatches(e.name, query)) return null;
    for (final a in aliases[e.id] ?? const <String>{}) {
      if (searchMatches(a, query)) return a;
    }
    return null;
  }

  /// Filters and orders: the exercise that is called what was typed (or starts with it, from two words on) first, then favorites,
  /// then my routine exercises, then name; with a muscle, exercises where it is a prime mover first.
  List<ExerciseInfo> apply(Iterable<ExerciseInfo> all, {Map<String, Set<String>> aliases = const {}, Set<String> routineIds = const {}}) {
    final out = all.where((e) => matches(e, aliases: aliases, routineIds: routineIds)).toList();
    final words = searchTokens(query), typed = words.join(' ');
    int rank(ExerciseInfo e) {
      var r = 0;
      if (typed.isNotEmpty) {
        final name = searchTokens(e.name).join(' ');
        if (name != typed) r += words.length > 1 && name.startsWith(typed) ? 8 : 16;
      }
      if (!e.isFavorite) r += 4;
      if (!routineIds.contains(e.id)) r += 2;
      if (muscle != null && (e.targets.weights[muscle] ?? 0) < MuscleTargets.primaryThreshold) r += 1;
      return r;
    }

    out.sort((a, b) {
      final c = rank(a).compareTo(rank(b));
      return c != 0 ? c : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return out;
  }
}
