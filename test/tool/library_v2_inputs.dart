// Inputs shared by the library v2 tools: the before-library-v2 snapshot(s) and every place that references an exercise id.
import 'dart:convert';
import 'dart:io';

import 'package:spotter/core/domain/load_types.dart';
import 'package:spotter/features/library/domain/load_kinds.dart';
import 'package:spotter/features/library/domain/v2/library_build.dart';

/// The id-keyed assets as they were before library v2 (the tools always start from these).
const beforeAssets = 'test/fixtures/library_v2/before_assets';

/// A frozen database export ({tables: {name: [row…]}}).
class Snapshot {
  Snapshot(this.label, Map<String, dynamic> json) : tables = (json['tables'] as Map<String, dynamic>).map((k, v) => MapEntry(k, (v as List).cast<Map<String, dynamic>>()));
  final String label;
  final Map<String, List<Map<String, dynamic>>> tables;

  static Snapshot? read(String label, String path) {
    final f = File(path);
    return f.existsSync() ? Snapshot(label, jsonDecode(f.readAsStringSync()) as Map<String, dynamic>) : null;
  }

  List<Map<String, dynamic>> t(String name) => tables[name] ?? const [];
  Map<String, String> get settings => {for (final r in t('app_settings')) r['key'] as String: r['value'] as String};
}

/// The snapshots of my data: the real one (gitignored, from my Liftoff export) when present, and the committed sample.
List<Snapshot> loadSnapshots() => [
      ?Snapshot.read('real', 'test/fixtures/private/before_real_db.json'),
      ?Snapshot.read('sample', 'test/fixtures/library_v2/sample/before_db.json'),
    ];

/// One exercise id referenced by my data, and where.
class Ref {
  Ref(this.id);
  final String id;
  int sets = 0;
  int liftoffSets = 0;
  int appSets = 0;
  bool inRoutine = false;
  int routineOrder = 1 << 30;
  final Set<String> names = {};
  final Set<String> where = {};
  final Set<String> liftoffNames = {};
}

Map<String, dynamic> _json(String path) => jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

/// Settings whose JSON value is keyed by exercise id (or a list of ids).
const exerciseKeyedSettings = ['rank_manual', 'rank_auto_on', 'rank_excluded_exercises', 'exercise_steps', 'exercise_patterns', 'form_resets'];
const gymExerciseMaps = ['per_exercise', 'type_overrides', 'max_loads', 'plate_specs'];

/// Every exercise id my data or the bundled data references, with where; [snapshot] = the real database (or the sample).
Map<String, Ref> collectRefs(Snapshot snap, {String root = beforeAssets}) {
  final refs = <String, Ref>{};
  Ref ref(String id) => refs[id] ??= Ref(id);

  final sessionSource = {for (final s in snap.t('sessions')) s['id']: s['source'] as String? ?? 'app'};
  final seById = {for (final se in snap.t('session_exercises')) se['id']: se};
  final setsBySe = <Object?, int>{};
  for (final s in snap.t('workout_sets')) {
    if (s['completed'] == 1 || s['completed'] == true) setsBySe[s['session_exercise_id']] = (setsBySe[s['session_exercise_id']] ?? 0) + 1;
  }
  for (final se in seById.values) {
    final r = ref(se['exercise_id'] as String)..where.add('history');
    final n = setsBySe[se['id']] ?? 0;
    r.sets += n;
    if (sessionSource[se['session_id']] == 'liftoff') {
      r.liftoffSets += n;
    } else {
      r.appSets += n;
    }
    if (se['display_name'] != null) r.names.add(se['display_name'] as String);
  }
  final routinePos = {for (final r in snap.t('routines')) r['id']: r['position'] as int? ?? 0};
  for (final re in snap.t('routine_exercises')) {
    final r = ref(re['exercise_id'] as String)
      ..where.add('routine')
      ..inRoutine = true;
    final order = (routinePos[re['routine_id']] ?? 0) * 100 + (re['position'] as int? ?? 0);
    if (order < r.routineOrder) r.routineOrder = order;
    if (re['display_name'] != null) r.names.add(re['display_name'] as String);
    if (re['program_slots'] != null) r.where.add('program slot');
  }
  for (final e in snap.t('ego_freezes')) {
    ref(e['exercise_id'] as String).where.add('ego flag');
  }
  for (final p in snap.t('pinned_videos')) {
    ref(p['exercise_id'] as String).where.add('pinned video');
  }
  for (final m in snap.t('media_matches')) {
    if (m['source'] == 'manual' || m['source'] == 'override') ref(m['exercise_id'] as String).where.add('media ${m['source']}');
  }
  for (final m in snap.t('edb_v2_maps')) {
    if (m['status'] == 'confirmed') ref(m['exercise_id'] as String).where.add('ExerciseDB V2 (confirmed)');
  }
  final settings = snap.settings;
  for (final key in exerciseKeyedSettings) {
    final raw = settings[key];
    if (raw == null || raw.isEmpty) continue;
    final v = jsonDecode(raw);
    for (final id in v is Map ? v.keys : (v as List)) {
      ref(id as String).where.add('setting $key');
    }
  }
  final gym = settings['gym_equipment'];
  if (gym != null) {
    final g = jsonDecode(gym) as Map<String, dynamic>;
    for (final k in gymExerciseMaps) {
      for (final id in ((g[k] as Map<String, dynamic>?) ?? const {}).keys) {
        ref(id).where.add('gym $k');
      }
    }
  }
  final custom = {for (final e in snap.t('exercises')) if (e['is_custom'] == 1 || e['is_custom'] == true) e['id'] as String};
  for (final id in custom) {
    if (refs.containsKey(id)) refs[id]!.where.add('custom');
  }

  // Bundled data.
  for (final r in (_json('$root/programs/my_routines.json')['routines'] as List)) {
    for (final e in ((r as Map)['exercises'] as List)) {
      final m = e as Map<String, dynamic>;
      ref(m['exercise_id'] as String)
        ..where.add('my_routines.json')
        ..names.add(m['name'] as String);
    }
  }
  void liftoff(String? id, String name) {
    if (id == null) return;
    ref(id)
      ..where.add('Liftoff name map')
      ..liftoffNames.add(name);
  }

  for (final e in (_json('$root/liftoff_name_map.json')['map'] as Map<String, dynamic>).entries) {
    final v = e.value;
    if (v is String) {
      liftoff(v, e.key);
    } else if (v is Map) {
      liftoff(v['id'] as String?, e.key);
      if (v['custom'] != null) liftoff('liftoff_${_slug(e.key)}', e.key);
      for (final b in (v['by_weight'] as List? ?? const [])) {
        liftoff((b as Map)['id'] as String?, e.key);
      }
    }
  }
  for (final id in (_json('$root/exercise_muscles.json')['exercises'] as Map).keys) {
    ref(id as String).where.add('hand-authored muscles');
  }
  for (final st in (_json('$root/strength_standards.json')['standards'] as List)) {
    for (final id in ((st as Map)['exercise_ids'] as List? ?? const [])) {
      ref(id as String).where.add('strength standard');
    }
  }
  for (final id in (_json('$root/media_overrides.json')['overrides'] as Map).keys) {
    ref(id as String).where.add('media override (asset)');
  }
  for (final id in {...assistedExerciseIds, ...extraBodyweightExerciseIds}) {
    ref(id).where.add('load kind (code)');
  }
  final catalog = {for (final e in snap.t('exercises')) e['id']};
  // Only ids that exist (a Liftoff custom that was never imported has no row and no data).
  refs.removeWhere((id, _) => !catalog.contains(id));
  return refs;
}

String _slug(String name) => name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_|_$'), '');

/// My exercises in order of importance: routine order, then most sets, then id.
List<Ref> mineOrder(Map<String, Ref> refs) => refs.values.toList()
  ..sort((a, b) {
    final c = a.routineOrder.compareTo(b.routineOrder);
    if (c != 0) return c;
    final s = b.sets.compareTo(a.sets);
    return s != 0 ? s : a.id.compareTo(b.id);
  });

List<OldExercise> oldCatalog(Snapshot snap) => [
      for (final e in snap.t('exercises'))
        OldExercise(
          id: e['id'] as String,
          name: e['name'] as String,
          equipment: e['equipment'] as String?,
          source: (e['is_custom'] == 1 || e['is_custom'] == true) ? 'custom' : e['source'] as String? ?? 'fedb',
          isCustom: e['is_custom'] == 1 || e['is_custom'] == true,
          mechanic: e['mechanic'] as String?,
        ),
    ];

/// The load type each old exercise had (same function the app used: name + equipment + assisted ids).
Map<String, LoadType> oldLoadTypes(Snapshot snap) => {
      for (final e in snap.t('exercises'))
        e['id'] as String: (() {
          final id = e['id'] as String;
          var t = classifyLoad(name: e['name'] as String, equipment: e['equipment'] as String?, assisted: isAssisted(id));
          if (t == LoadType.other && extraBodyweightExerciseIds.contains(id)) t = LoadType.bodyweight;
          return t;
        })(),
    };
