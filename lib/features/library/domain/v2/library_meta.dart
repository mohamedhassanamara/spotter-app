/// Spotter's exercises as the app sees them at run time: assets/library/library.json (names, other names and steps written by
/// tool/exercise_media/to_app.py), loaded once at start (bootstrap), like [ExerciseMuscleTable].
library;

import 'dart:convert';

import '../../../../core/domain/load_types.dart';
import '../../../../core/domain/muscles.dart';

/// One library exercise's metadata (the row in the exercises table carries the same name, equipment and muscles).
class LibraryItem {
  LibraryItem({
    required this.id,
    required this.name,
    required this.aliases,
    required this.equipment,
    required this.gear,
    required this.load,
    required this.mechanic,
    required this.primary,
    required this.secondary,
    required this.targets,
    required this.instructions,
    required this.fixKey,
    required this.hidden,
    this.kit = const [],
  });

  final String id;
  String name;

  /// Other names it is found under.
  final List<String> aliases;
  final String? equipment;

  /// Gear label: Barbell, Machine, Smith Machine, EZ-Bar… ('' = bodyweight).
  final String gear;
  final LoadType load;
  final String? mechanic;
  final List<String> primary;
  final List<String> secondary;
  MuscleTargets targets;
  final List<String> instructions;

  /// What a [LibraryFix] saved on the device calls this exercise.
  final String fixKey;

  /// What one needs for it (the keys of `Gear`), as in its picture; empty for bodyweight.
  final List<String> kit;

  /// Not offered in the library: its muscles are not checked yet.
  bool hidden;

  /// Shown in the library list.
  bool get listed => !hidden;

  static LibraryItem fromJson(Map<String, dynamic> j) {
    List<String> list(String k) => ((j[k] as List?) ?? const []).cast<String>();
    final id = j['id'] as String;
    return LibraryItem(
      id: id,
      name: j['name'] as String,
      aliases: list('aliases'),
      equipment: j['equipment'] as String?,
      gear: j['gear'] as String? ?? '',
      load: LoadType.values.byName(j['load'] as String),
      mechanic: j['mechanic'] as String?,
      primary: list('primary'),
      secondary: list('secondary'),
      targets: MuscleTargets({
        for (final e in ((j['targets'] as Map<String, dynamic>?) ?? const {}).entries) ?Muscle.fromKey(e.key): (e.value as num).toDouble(),
      }),
      instructions: list('instructions'),
      fixKey: j['old_key'] as String? ?? (id.startsWith('edbv1_') ? id.substring(6) : id),
      hidden: j['hidden'] == true,
      kit: list('kit'),
    );
  }
}

/// An exercise the library adds as a custom one (it keeps the custom id its history already has).
class LibraryCustom {
  const LibraryCustom({
    required this.id,
    required this.name,
    this.equipment,
    this.mechanic,
    this.primary = const [],
    this.secondary = const [],
    this.instructions = const [],
    this.kit = const [],
  });
  final String id;
  final String name;
  final String? equipment;
  final String? mechanic;
  final List<String> primary;
  final List<String> secondary;
  final List<String> instructions;
  final List<String> kit;
}

/// A correction made on this device by an older version (its review screen is gone; what it saved still counts, since ranks depend on it).
class LibraryFix {
  const LibraryFix({this.name, this.primary, this.approve = false});
  final String? name;
  final Muscle? primary;
  final bool approve;

  static LibraryFix fromJson(Map<String, dynamic> j) => LibraryFix(
        name: j['name'] as String?,
        primary: j['primary'] == null ? null : Muscle.fromKey(j['primary'] as String),
        approve: j['approve'] == true,
      );

  static Map<String, LibraryFix> parseAll(String? json) {
    if (json == null || json.isEmpty) return {};
    final raw = jsonDecode(json) as Map<String, dynamic>;
    final map = (raw['overrides'] as Map<String, dynamic>?) ?? const {};
    return {for (final e in map.entries) e.key: fromJson(e.value as Map<String, dynamic>)};
  }
}

/// The loaded library.
class LibraryMeta {
  LibraryMeta._();

  static const assetPath = 'assets/library/library.json';
  static const idMapPath = 'assets/library/id_map.json';

  /// App setting holding the [LibraryFix]es made on this device.
  static const fixesKey = 'library_fixes';

  static Map<String, LibraryItem> _byId = const {};
  static List<LibraryCustom> _customs = const [];
  static Set<String> _pictured = const {};
  static int version = 0;

  static bool get isLoaded => _byId.isNotEmpty;
  static Iterable<LibraryItem> get items => _byId.values;
  static List<LibraryCustom> get customs => _customs;
  static LibraryItem? of(String id) => _byId[id];

  static void load(String json, {Map<String, LibraryFix> fixes = const {}}) {
    final j = jsonDecode(json) as Map<String, dynamic>;
    version = j['version'] as int? ?? 1;
    _byId = {for (final e in j['exercises'] as List) (e as Map<String, dynamic>)['id'] as String: LibraryItem.fromJson(e)};
    _customs = [
      for (final c in (j['customs'] as List? ?? const []))
        LibraryCustom(
          id: (c as Map<String, dynamic>)['id'] as String,
          name: c['name'] as String,
          equipment: c['equipment'] as String?,
          mechanic: c['mechanic'] as String?,
          primary: ((c['primary'] as List?) ?? const []).cast<String>(),
          secondary: ((c['secondary'] as List?) ?? const []).cast<String>(),
          instructions: ((c['instructions'] as List?) ?? const []).cast<String>(),
          kit: ((c['kit'] as List?) ?? const []).cast<String>(),
        ),
    ];
    _pictured = {..._byId.keys, for (final c in _customs) c.id};
    applyFixes(fixes);
  }

  static void applyFixes(Map<String, LibraryFix> fixes) {
    if (fixes.isEmpty) return;
    for (final item in _byId.values) {
      final f = fixes[item.fixKey];
      if (f == null) continue;
      if (f.name != null) item.name = f.name!;
      if (f.primary != null) item.targets = withPrimary(item.targets, f.primary!);
      if (f.approve) item.hidden = false;
    }
  }

  /// Every exercise the app ships has its own pictures; only the ones people add themselves have none.
  static bool hasPicture(String id) => _pictured.contains(id);

  /// What one needs for one of our exercises; null for one someone added.
  static List<String>? kitOf(String id) => _byId[id]?.kit ?? _customs.where((c) => c.id == id).firstOrNull?.kit;

  /// The movement, one position after the other (animated, see-through background).
  static String stepsAsset(String id) => 'assets/library/steps/$id.webp';

  /// One position, for lists.
  static String smallAsset(String id) => 'assets/library/small/$id.webp';

  /// Test hook.
  static void reset() {
    _byId = const {};
    _customs = const [];
    _pictured = const {};
  }
}

/// [t] with [primary] as the one prime mover (1.0); other muscles at 1.0 drop to 0.5.
MuscleTargets withPrimary(MuscleTargets t, Muscle primary) {
  final out = <Muscle, double>{
    for (final e in t.weights.entries)
      if (e.key != primary) e.key: e.value >= 1.0 ? 0.5 : e.value,
  };
  out[primary] = 1.0;
  return MuscleTargets(out);
}

/// Done on a Smith machine (the bar's own weight is part of a both-sides plate load). v2 ids (edbv1_…) don't say so; the library does.
bool isSmithExercise(String exerciseId) => LibraryMeta.of(exerciseId)?.gear == 'Smith Machine' || exerciseId.toLowerCase().contains('smith');

/// The v2 id map (old id → v2 id).
Map<String, String> parseIdMap(String json) => ((jsonDecode(json) as Map<String, dynamic>)['map'] as Map<String, dynamic>).cast<String, String>();
