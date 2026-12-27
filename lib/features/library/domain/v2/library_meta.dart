/// The v2 library as the app sees it at run time: assets/library/library.json (built by test/tool/library_v2_build_test.dart)
/// plus the Library review quick fixes saved on the device. Loaded once at start (bootstrap), like [ExerciseMuscleTable].
library;

import 'dart:convert';

import '../../../../core/domain/load_types.dart';
import '../../../../core/domain/muscles.dart';
import 'library_build.dart' show withPrimary;

/// One library exercise's metadata (the row in the exercises table carries the same name, equipment and muscles).
class LibraryItem {
  LibraryItem({
    required this.id,
    required this.media,
    required this.file,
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
    required this.sourceName,
    required this.sourceEquipment,
    required this.sourceTarget,
    required this.bodyPart,
    required this.review,
    required this.mine,
    required this.routine,
    required this.handAuthored,
    required this.rejectGif,
    required this.gifBundled,
    required this.merged,
    this.noGif = false,
  });

  final String id;

  /// Dataset media id (`thumbs/<media>.jpg`, `gifs/<media>.gif`) and file stem (`videos/<file>.gif` upstream).
  final String media;
  final String file;
  String name;
  final List<String> aliases;
  final String? equipment;

  /// v2 gear label: Barbell, Machine, Smith Machine, EZ-Bar… ('' = bodyweight).
  final String gear;
  final LoadType load;
  final String? mechanic;
  final List<String> primary;
  final List<String> secondary;
  MuscleTargets targets;
  final List<String> instructions;
  final String sourceName;
  final String sourceEquipment;
  final String sourceTarget;
  final String bodyPart;

  /// Validation problems; non-empty = in the review queue (hidden from the library unless mine or approved).
  List<String> review;
  final bool mine;
  final bool routine;
  final bool handAuthored;
  bool rejectGif;
  final bool gifBundled;

  /// The dataset has no animation for this entry (its GIF is missing upstream): the thumbnail is shown instead.
  final bool noGif;
  bool approved = false;

  /// Duplicates merged into this entry: their dataset names are aliases, their media unused.
  final List<String> merged;

  bool get inReview => review.isNotEmpty && !approved;

  /// Shown in the library list (the review queue stays out unless it is one of mine).
  bool get listed => !inReview || mine;
  /// Its own still (thumbnail); false when the media was rejected in review (wrong movement): then the silhouette.
  bool get hasThumb => !rejectGif;
  bool get hasGif => !rejectGif && !noGif;

  static LibraryItem fromJson(Map<String, dynamic> j) {
    List<String> list(String k) => ((j[k] as List?) ?? const []).cast<String>();
    return LibraryItem(
      id: j['id'] as String,
      media: j['media'] as String,
      file: j['file'] as String,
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
      sourceName: j['source_name'] as String? ?? '',
      sourceEquipment: j['source_equipment'] as String? ?? '',
      sourceTarget: j['source_target'] as String? ?? '',
      bodyPart: j['body_part'] as String? ?? '',
      review: list('review'),
      mine: j['mine'] == true,
      routine: j['routine'] == true,
      handAuthored: j['hand'] == true,
      rejectGif: j['reject_gif'] == true,
      gifBundled: j['gif_bundled'] == true,
      noGif: j['no_gif'] == true,
      merged: [for (final m in (j['merged'] as List?) ?? const []) (m as Map<String, dynamic>)['name'] as String],
    );
  }
}

/// A routine custom the library seeds on a fresh install (exercises with no faithful v2 entry).
class LibraryCustom {
  const LibraryCustom({required this.id, required this.name, this.equipment, this.mechanic, this.primary = const [], this.secondary = const []});
  final String id;
  final String name;
  final String? equipment;
  final String? mechanic;
  final List<String> primary;
  final List<String> secondary;
}

/// A Library review quick fix, keyed by media id (same shape as tool/library/overrides.json, so an export can be pasted there).
class LibraryFix {
  const LibraryFix({this.name, this.primary, this.rejectGif = false, this.approve = false});
  final String? name;
  final Muscle? primary;
  final bool rejectGif;
  final bool approve;

  bool get isEmpty => name == null && primary == null && !rejectGif && !approve;

  LibraryFix copyWith({String? name, Muscle? primary, bool? rejectGif, bool? approve}) => LibraryFix(
        name: name ?? this.name,
        primary: primary ?? this.primary,
        rejectGif: rejectGif ?? this.rejectGif,
        approve: approve ?? this.approve,
      );

  Map<String, Object?> toJson() => {
        if (name != null) 'name': name,
        if (primary != null) 'primary': primary!.key,
        if (rejectGif) 'reject_gif': true,
        if (approve) 'approve': true,
      };

  static LibraryFix fromJson(Map<String, dynamic> j) => LibraryFix(
        name: j['name'] as String?,
        primary: j['primary'] == null ? null : Muscle.fromKey(j['primary'] as String),
        rejectGif: j['reject_gif'] == true,
        approve: j['approve'] == true,
      );

  static Map<String, LibraryFix> parseAll(String? json) {
    if (json == null || json.isEmpty) return {};
    final raw = jsonDecode(json) as Map<String, dynamic>;
    final map = (raw['overrides'] as Map<String, dynamic>?) ?? const {};
    return {for (final e in map.entries) e.key: fromJson(e.value as Map<String, dynamic>)};
  }

  /// Borrowed demos: custom exercise id → media id of the similar library exercise whose animation it shows, or null
  /// (keep the silhouette, overriding a bundled choice).
  static Map<String, String?> parseBorrowed(String? json) {
    if (json == null || json.isEmpty) return {};
    final raw = jsonDecode(json) as Map<String, dynamic>;
    return ((raw['borrowed_demos'] as Map<String, dynamic>?) ?? const {}).map((k, v) => MapEntry(k, v as String?));
  }

  /// The tool/library/overrides.json document.
  static String exportAll(Map<String, LibraryFix> fixes, {Map<String, String?> borrowed = const {}}) => const JsonEncoder.withIndent(' ').convert({
        'schema_version': 1,
        'description': 'Quick fixes from Settings -> Debug -> Library review (export there, paste here). overrides: keyed by dataset media id; '
            'fields name, primary (one of the 20 muscle keys), reject_gif, approve (accept a review-queue entry), exclude. borrowed_demos: '
            'custom exercise id -> media id of a similar library exercise whose animation it shows ("Similar movement"), or null for the '
            'silhouette; identity, history, muscles and ranks never change. Applied by every rebuild.',
        'overrides': {for (final e in (fixes.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))) if (!e.value.isEmpty) e.key: e.value.toJson()},
        'borrowed_demos': Map.fromEntries(borrowed.entries.toList()..sort((a, b) => a.key.compareTo(b.key))),
      });
}

/// A library exercise offered as the demo of a custom exercise (second matching pass, built by the library tool).
class BorrowCandidate {
  const BorrowCandidate({required this.media, required this.name, required this.score, this.why = ''});
  final String media;
  final String name;
  final double score;
  final String why;

  static BorrowCandidate fromJson(Map<String, dynamic> j) =>
      BorrowCandidate(media: j['media'] as String, name: j['name'] as String, score: (j['score'] as num).toDouble(), why: j['why'] as String? ?? '');
}

/// The loaded library.
class LibraryMeta {
  LibraryMeta._();

  static const assetPath = 'assets/library/library.json';
  static const idMapPath = 'assets/library/id_map.json';

  /// App setting holding the Library review fixes made on this device.
  static const fixesKey = 'library_fixes';

  static Map<String, LibraryItem> _byId = const {};
  static Map<String, String> _borrowed = {};
  static Map<String, List<BorrowCandidate>> _candidates = const {};
  static List<LibraryCustom> _customs = const [];
  static int version = 0;
  static String mediaBase = '';
  static Map<String, String> source = const {};

  static bool get isLoaded => _byId.isNotEmpty;
  static Iterable<LibraryItem> get items => _byId.values;
  static List<LibraryCustom> get customs => _customs;
  static LibraryItem? of(String id) => _byId[id];

  static void load(String json, {Map<String, LibraryFix> fixes = const {}, Map<String, String?> borrowed = const {}}) {
    final j = jsonDecode(json) as Map<String, dynamic>;
    version = j['version'] as int? ?? 1;
    mediaBase = j['media_base'] as String? ?? '';
    source = ((j['source'] as Map<String, dynamic>?) ?? const {}).map((k, v) => MapEntry(k, '$v'));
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
        ),
    ];
    _candidates = {
      for (final e in ((j['custom_candidates'] as Map<String, dynamic>?) ?? const {}).entries)
        e.key: [for (final c in e.value as List) BorrowCandidate.fromJson(c as Map<String, dynamic>)],
    };
    _borrowed = {...((j['borrowed_demos'] as Map<String, dynamic>?) ?? const {}).cast<String, String>()};
    _byMedia.clear();
    applyFixes(fixes);
    applyBorrowed(borrowed);
  }

  /// Device choices on top of the bundled ones (null = keep the silhouette).
  static void applyBorrowed(Map<String, String?> borrowed) {
    for (final e in borrowed.entries) {
      if (e.value == null) {
        _borrowed.remove(e.key);
      } else {
        _borrowed[e.key] = e.value!;
      }
    }
  }

  /// The similar library exercise whose animation a custom exercise shows ("Similar movement"), if one was approved.
  static LibraryItem? borrowedFor(String customId) {
    final m = _borrowed[customId];
    return m == null ? null : byMedia(m);
  }

  /// Candidates offered for a custom exercise's borrowed demo, best first.
  static List<BorrowCandidate> candidatesFor(String customId) => _candidates[customId] ?? const [];
  static Iterable<String> get customsWithCandidates => _candidates.keys;

  /// Library review fixes on top of the asset (by media id).
  static void applyFixes(Map<String, LibraryFix> fixes) {
    if (fixes.isEmpty) return;
    for (final item in _byId.values) {
      final f = fixes[item.media];
      if (f == null) continue;
      if (f.name != null) item.name = f.name!;
      if (f.primary != null) item.targets = withPrimary(item.targets, f.primary!);
      if (f.rejectGif) item.rejectGif = true;
      if (f.approve) item.approved = true;
    }
  }

  /// The upstream GIF at the pinned commit (downloaded once into the permanent cache when not bundled).
  static String gifUrl(LibraryItem i) => '${mediaBase}videos/${i.file}.gif';
  static String thumbAsset(LibraryItem i) => 'assets/library/thumbs/${i.media}.jpg';
  static String gifAsset(LibraryItem i) => 'assets/library/gifs/${i.media}.gif';

  /// The GIF media id at the end of a pinned URL (".../videos/0025-EIeI8Vf.gif" → EIeI8Vf), else null.
  static String? mediaOfUrl(String url) {
    if (!url.startsWith(mediaBase) || mediaBase.isEmpty) return null;
    final m = RegExp(r'/videos/\d+-([^/.]+)\.gif$').firstMatch(url);
    return m?.group(1);
  }

  static final Map<String, LibraryItem> _byMedia = {};
  static LibraryItem? byMedia(String media) {
    if (_byMedia.length != _byId.length) {
      _byMedia
        ..clear()
        ..addAll({for (final i in _byId.values) i.media: i});
    }
    return _byMedia[media];
  }

  /// Test hook.
  static void reset() {
    _byId = const {};
    _borrowed = {};
    _candidates = const {};
    _customs = const [];
    _byMedia.clear();
  }
}

/// Done on a Smith machine (the bar's own weight is part of a both-sides plate load). v2 ids (edbv1_…) don't say so; the library does.
bool isSmithExercise(String exerciseId) => LibraryMeta.of(exerciseId)?.gear == 'Smith Machine' || exerciseId.toLowerCase().contains('smith');

/// The v2 id map (old id → v2 id).
Map<String, String> parseIdMap(String json) => ((jsonDecode(json) as Map<String, dynamic>)['map'] as Map<String, dynamic>).cast<String, String>();
