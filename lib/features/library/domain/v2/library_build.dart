/// Library v2 build: the canonical source (hasaneyldrm/exercises-dataset) → named, muscle-mapped, validated and deduplicated
/// entries; then every old exercise → its v2 id (or none). Pure: tool code feeds it the files and writes the results
/// (test/tool/library_v2_build_test.dart).
library;

import '../../../../core/domain/load_types.dart';
import '../../../../core/domain/muscles.dart';
import 'library_dedupe.dart';
import 'library_muscles.dart';
import 'library_naming.dart';
import 'strict_match.dart';

/// One record of data/exercises.json.
class DatasetEntry {
  const DatasetEntry({
    required this.sourceId,
    required this.mediaId,
    required this.name,
    required this.equipment,
    required this.target,
    required this.secondary,
    required this.bodyPart,
    required this.file,
    this.steps = const [],
  });
  final String sourceId;
  final String mediaId;
  final String name;
  final String equipment;
  final String target;
  final List<String> secondary;
  final String bodyPart;

  /// File stem of the media, e.g. "0025-EIeI8Vf" (`images/<file>.jpg`, `videos/<file>.gif`).
  final String file;
  final List<String> steps;

  factory DatasetEntry.fromJson(Map<String, dynamic> j) => DatasetEntry(
        sourceId: j['id'] as String,
        mediaId: j['media_id'] as String,
        name: j['name'] as String,
        equipment: j['equipment'] as String,
        target: j['target'] as String,
        secondary: (j['secondary_muscles'] as List<dynamic>? ?? const []).cast<String>(),
        bodyPart: j['body_part'] as String? ?? '',
        file: (j['gif_url'] as String).split('/').last.replaceAll('.gif', ''),
        steps: ((j['instruction_steps'] as Map<String, dynamic>?)?['en'] as List<dynamic>? ?? const []).cast<String>(),
      );
}

/// Why an entry is not in the library at all (not loggable strength work).
String? exclusionReason(DatasetEntry e) {
  final n = e.name.toLowerCase();
  if (e.bodyPart == 'cardio' || e.target == 'cardiovascular system') return 'cardio';
  if (n.contains('stretch') || n.contains(' pose') || n.endsWith('pose')) return 'stretch';
  return null;
}

/// Dataset equipment → the app's equipment vocabulary (the column older code reads: EquipmentKind, load types, export).
String appEquipment(String datasetEquipment) => switch (datasetEquipment) {
      'barbell' || 'olympic barbell' || 'trap bar' => 'barbell',
      'ez barbell' => 'e-z curl bar',
      'dumbbell' => 'dumbbell',
      'cable' => 'cable',
      'leverage machine' || 'smith machine' || 'sled machine' => 'machine',
      'kettlebell' => 'kettlebells',
      'band' || 'resistance band' => 'bands',
      'medicine ball' => 'medicine ball',
      'stability ball' || 'bosu ball' => 'exercise ball',
      'roller' || 'wheel roller' => 'foam roll',
      'body weight' || 'weighted' || 'assisted' => 'body only',
      _ => 'other',
    };

final RegExp _compound = RegExp(
    r'press|row|squat|deadlift|lunge|pull-up|chin-up|\bdip\b|pulldown|clean|snatch|jerk|thrust|push-up|step-up|good morning|swing|muscle-up|bridge|hack|split|burpee|thruster');

/// Compound (multi-joint) or isolation, for default rep ranges.
String mechanicFor(String name) => _compound.hasMatch(name.toLowerCase()) && !RegExp(r'calf|wrist|triceps|leg press calf', caseSensitive: false).hasMatch(name)
    ? 'compound'
    : 'isolation';

/// Load type and the "How to log" rule from the equipment: Smith and sleds are plate-loaded on both sides, T-bar and pendulum
/// on one horn, assisted machines log negative assistance, lever machines are pin stacks unless the movement is a plate-loaded
/// classic (leg press, hack squat).
LoadType loadTypeFor({required String gear, required String name, required String datasetEquipment}) {
  final n = name.toLowerCase();
  if (datasetEquipment == 'leverage machine' && n.startsWith('assisted ')) return LoadType.assisted;
  if (RegExp(r't-bar|landmine|pendulum|belt squat').hasMatch(n) && gear != 'Cable') return LoadType.plateOneSide;
  return switch (gear) {
    'Smith Machine' || 'Sled' => LoadType.plateBothSides,
    'Machine' => RegExp(r'leg press|hack squat|plate[- ]loaded|iso[- ]lateral').hasMatch(n) ? LoadType.plateBothSides : LoadType.stack,
    'Cable' => LoadType.stack,
    'Barbell' || 'EZ-Bar' || 'Trap Bar' => LoadType.barbell,
    'Dumbbell' => LoadType.dumbbell,
    'Kettlebell' => LoadType.kettlebell,
    '' || 'Weighted' => LoadType.bodyweight,
    _ => LoadType.other,
  };
}

/// An exercise of the old library (or a custom one), as the migration sees it.
class OldExercise {
  const OldExercise({required this.id, required this.name, this.equipment, this.source, this.isCustom = false, this.mechanic});
  final String id;
  final String name;
  final String? equipment;

  /// fedb | wger | edb_v1 | custom
  final String? source;
  final bool isCustom;
  final String? mechanic;
}

/// A hand decision for one of my exercises: the dataset entry it is (by media id) or "custom".
class Pin {
  const Pin({this.media, this.custom = false, this.reason = ''});
  final String? media;
  final bool custom;
  final String reason;
}

/// A quick fix from Settings → Debug → Library review (assets/library/overrides.json), keyed by media id.
class EntryOverride {
  const EntryOverride({this.name, this.primary, this.rejectGif = false, this.approve = false, this.exclude = false});
  final String? name;
  final Muscle? primary;
  final bool rejectGif;

  /// Accept the entry into the library although it fails validation.
  final bool approve;
  final bool exclude;
}

/// One v2 library entry.
class LibraryEntry {
  LibraryEntry({
    required this.id,
    required this.dataset,
    required this.named,
    required this.targets,
    required this.problems,
    required this.merged,
    required this.loadType,
    this.aliases = const {},
    this.mine = false,
    this.handAuthored = false,
    this.rejectGif = false,
    this.approved = false,
    this.mechanic,
  });

  String id;
  final DatasetEntry dataset;
  NamedExercise named;
  MuscleTargets targets;
  List<String> problems;

  /// Duplicates merged into this entry (their GIFs are not used; their names are aliases).
  final List<DatasetEntry> merged;
  LoadType loadType;
  Set<String> aliases;
  bool mine;
  bool handAuthored;
  bool rejectGif;
  bool approved;
  String? mechanic;

  String get name => named.name;
  bool get inReview => problems.isNotEmpty && !approved;

  /// In the library UI: valid, approved, or one of mine (my exercises are never hidden).
  bool get listed => !inReview || mine;
}

/// The whole build result.
class LibraryBuild {
  LibraryBuild({required this.entries, required this.excluded, required this.clusters, required this.idMap, required this.matches});
  final List<LibraryEntry> entries;
  final List<(DatasetEntry, String)> excluded;
  final List<DedupeCluster> clusters;

  /// Old id → v2 id, for every old id whose exercise lives on under another id.
  final Map<String, String> idMap;

  /// Old id → how it was matched ('pin', 'exact', 'alias', 'fuzzy', 'media', 'same id') or 'custom' / 'none'.
  final Map<String, String> matches;
}

/// The v2 id of an entry nobody adopted: the ExerciseDB media id, the scheme the app already used for V1 entries.
String naturalId(DatasetEntry e) => 'edbv1_${e.mediaId}';

/// Builds the library.
///
/// - [mine]: old ids with my data (history, routines, settings, assets), most important first (routine ids, then by sets).
/// - [pins]: hand decisions for my exercises (win over matching). - [handAuthored]: muscle contributions that always win.
/// - [oldLoadTypes]: the load type my exercises had before, kept so suggestions and plate maths do not change.
LibraryBuild buildLibrary({
  required List<DatasetEntry> dataset,
  required List<OldExercise> old,
  required List<String> mine,
  Map<String, Pin> pins = const {},
  Map<String, EntryOverride> overrides = const {},
  Map<String, MuscleTargets> handAuthored = const {},
  Map<String, LoadType> oldLoadTypes = const {},
}) {
  final excluded = <(DatasetEntry, String)>[];
  final kept = <DatasetEntry>[];
  final pinnedMedia = {for (final p in pins.values) ?p.media};
  for (final e in dataset) {
    final why = overrides[e.mediaId]?.exclude == true ? 'excluded in review' : exclusionReason(e);
    // A pinned entry (one of my exercises) is never excluded.
    if (why != null && !pinnedMedia.contains(e.mediaId)) {
      excluded.add((e, why));
    } else {
      kept.add(e);
    }
  }
  final bySource = {for (final e in kept) e.sourceId: e};
  final named = {for (final e in kept) e.sourceId: nameExercise(e.name, e.equipment)};
  final clusters = dedupe([for (final e in kept) DedupeItem(sourceId: e.sourceId, named: named[e.sourceId]!)]);

  final entries = <LibraryEntry>[];
  final byMedia = <String, LibraryEntry>{};
  for (final c in clusters) {
    final d = bySource[c.keeper.sourceId]!;
    var n = c.keeper.named;
    final o = overrides[d.mediaId];
    if (o?.name != null) n = NamedExercise(name: o!.name!, marker: n.marker, movement: normalizeSpelling(o.name!), gear: n.gear);
    var targets = mapDatasetMuscles(name: n.name, target: d.target, secondary: d.secondary, bodyPart: d.bodyPart);
    if (o?.primary != null) targets = withPrimary(targets, o!.primary!);
    final merged = [for (final m in c.merged) bySource[m.sourceId]!];
    final entry = LibraryEntry(
      id: naturalId(d),
      dataset: d,
      named: n,
      targets: targets,
      problems: validateMuscles(n.name, targets),
      merged: merged,
      loadType: loadTypeFor(gear: n.gear, name: n.name, datasetEquipment: d.equipment),
      aliases: {d.name, for (final m in merged) m.name},
      rejectGif: o?.rejectGif ?? false,
      approved: o?.approve ?? false,
      mechanic: mechanicFor(n.name),
    );
    entries.add(entry);
    byMedia[d.mediaId] = entry;
    for (final m in merged) {
      byMedia[m.mediaId] = entry;
    }
  }

  // Old exercises → v2 entries: pins, then the old entry's own ExerciseDB GIF (V1 entries are that dataset entry), then the
  // strict matcher. Review-queue entries take part: one of mine may be in it.
  final matcher = StrictMatcher([
    for (final e in entries) MatchTarget(id: e.dataset.mediaId, name: e.name, gear: e.named.gear, aliases: e.aliases.toList()),
  ]);
  final target = <String, LibraryEntry>{};
  final how = <String, String>{};
  for (final o in old) {
    final pin = pins[o.id];
    if (pin != null) {
      if (pin.custom) {
        how[o.id] = 'custom';
        continue;
      }
      final e = byMedia[pin.media];
      if (e == null) throw StateError('pin ${o.id} → ${pin.media}: no such entry in the build');
      target[o.id] = e;
      how[o.id] = 'pin';
      continue;
    }
    if (o.id.startsWith('edbv1_') && !o.isCustom) {
      final e = byMedia[o.id.substring(6)];
      if (e != null) {
        target[o.id] = e;
        how[o.id] = 'media';
        continue;
      }
    }
    final m = matcher.match(name: o.name, equipment: o.equipment);
    if (m != null) {
      target[o.id] = byMedia[m.target.id]!;
      how[o.id] = m.method.name;
    } else {
      how[o.id] = o.isCustom ? 'custom' : 'none';
    }
  }

  // Ids: an entry that one of my exercises maps to keeps my exercise's id (history, settings and assets keep pointing at it);
  // the most important of mine wins when several of mine merge. Everything else gets its natural id.
  final rank = {for (final (i, id) in mine.indexed) id: i};
  final adopters = <LibraryEntry, List<String>>{};
  for (final e in target.entries) {
    if (rank.containsKey(e.key)) (adopters[e.value] ??= []).add(e.key);
  }
  final oldById = {for (final o in old) o.id: o};
  for (final a in adopters.entries) {
    final ids = a.value..sort((x, y) => rank[x]!.compareTo(rank[y]!));
    final entry = a.key;
    entry
      ..id = ids.first
      ..mine = true;
    // My names become aliases; my hand-authored muscles and my old load type win.
    for (final id in ids) {
      final o = oldById[id];
      if (o != null) entry.aliases.add(o.name);
    }
    final hand = [for (final id in ids) ?handAuthored[id]].firstOrNull;
    if (hand != null) {
      entry
        ..targets = hand
        ..handAuthored = true
        ..problems = validateMuscles(entry.name, hand);
    }
    final load = oldLoadTypes[ids.first];
    if (load != null) entry.loadType = load;
    final mech = oldById[ids.first]?.mechanic;
    if (mech != null) entry.mechanic = mech;
  }

  final idMap = <String, String>{};
  for (final e in target.entries) {
    if (e.key != e.value.id) idMap[e.key] = e.value.id;
  }
  final ids = <String>{};
  for (final e in entries) {
    if (!ids.add(e.id)) throw StateError('duplicate v2 id ${e.id}');
    // Aliases never repeat the name itself.
    e.aliases.removeWhere((a) => a.toLowerCase() == e.name.toLowerCase());
  }
  for (final e in how.entries) {
    if (e.value != 'custom' && e.value != 'none' && target[e.key]!.id == e.key) how[e.key] = '${e.value} (same id)';
  }
  return LibraryBuild(entries: entries, excluded: excluded, clusters: clusters, idMap: idMap, matches: how);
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
