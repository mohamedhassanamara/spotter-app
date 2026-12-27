import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../../core/domain/gym.dart';
import '../../../core/settings/app_settings.dart';
import '../../coach/data/gym_repository.dart';
import '../../ranks/data/rank_exclusions.dart';
import '../domain/v2/library_meta.dart';

/// One old exercise id moved to a v2 id.
class LibraryRemap {
  const LibraryRemap({required this.from, required this.to, required this.fromName, required this.toName, required this.historyRows, required this.routineRows});
  final String from;
  final String to;
  final String fromName;
  final String toName;
  final int historyRows;
  final int routineRows;

  Map<String, Object?> toJson() =>
      {'from': from, 'from_name': fromName, 'to': to, 'to_name': toName, 'history_rows': historyRows, 'routine_rows': routineRows};
}

/// What an install did.
class LibraryInstallResult {
  const LibraryInstallResult({
    required this.remapped,
    required this.toCustom,
    required this.removed,
    required this.libraryRows,
    required this.customsSeeded,
    required this.backupWritten,
  });
  final List<LibraryRemap> remapped;

  /// Old library exercises with data and no faithful v2 entry: kept, as custom exercises (silhouette thumbnail).
  final List<({String id, String name})> toCustom;

  /// Old library exercises without any data, removed.
  final int removed;
  final int libraryRows;
  final int customsSeeded;
  final bool backupWritten;
}

/// Installs library v2 ([LibraryMeta], loaded first) and migrates an existing database onto it, without losing anything:
/// 1. a full export is written first (`Documents/backups/spotter-before-library-v2-…json`);
/// 2. the v2 rows are written (favourites kept);
/// 3. every old id in the id map moves to its v2 id everywhere: history, routines and program slots, ego flags, Jeff videos,
///    media, ExerciseDB V2 links, ranks and toggles, per-exercise equipment/steps/patterns/max load/plate setup, form resets;
///    the sets themselves are never touched (history keeps its values, only the exercise id it points to changes);
/// 4. an old library exercise with no v2 equivalent becomes custom when anything references it, else it is removed;
/// 5. the routine customs the library ships are added when missing.
/// Idempotent: runs again only when the bundled library's version changes.
class LibraryInstaller {
  LibraryInstaller(this._db);
  final AppDatabase _db;

  static const versionKey = 'library_v2_version';
  static const logKey = 'library_v2_log';

  /// The settings whose JSON value is keyed by exercise id (a map) or is a list of ids.
  static const exerciseKeyedSettings = [
    RankExclusions.manualKey,
    RankExclusions.autoKey,
    RankExclusions.legacyKey,
    SettingsModel.kExerciseSteps,
    SettingsModel.kExercisePatterns,
    GymRepository.formResetsKey,
  ];

  /// Maps inside the gym_equipment setting keyed by exercise id.
  static const gymExerciseMaps = ['per_exercise', 'type_overrides', 'max_loads', 'plate_specs'];

  Future<LibraryInstallResult?> ensureInstalled({required Map<String, String> idMap, DateTime? now}) async {
    assert(LibraryMeta.isLoaded, 'load LibraryMeta first');
    final installed = await _db.getSetting(versionKey);
    if (installed == '${LibraryMeta.version}') return null;

    final before = {for (final r in await _db.select(_db.exercises).get()) r.id: r};
    var backupWritten = false;
    if (installed == null && before.isNotEmpty && _db.saveExport != null) {
      // The real history must survive: the existing export, before anything changes. No backup, no migration.
      await _db.saveExport!('library-v2', await _db.exportAllTables());
      backupWritten = true;
    }

    final remapped = <LibraryRemap>[];
    final toCustom = <({String id, String name})>[];
    var removed = 0, seeded = 0;
    await _db.transaction(() async {
      // 2. v2 rows (names, muscles, equipment from the library; favourite kept).
      await _db.batch((b) {
        for (final i in LibraryMeta.items) {
          final row = ExercisesCompanion.insert(
            id: i.id,
            name: i.name,
            primaryMuscles: Value(jsonEncode(i.primary)),
            secondaryMuscles: Value(jsonEncode(i.secondary)),
            equipment: Value(i.equipment),
            level: const Value(null),
            mechanic: Value(i.mechanic),
            category: const Value('strength'),
            instructions: Value(jsonEncode(i.instructions)),
            images: const Value('[]'),
            extraImages: const Value('[]'),
            isCustom: const Value(false),
            source: const Value('library'),
            credit: const Value(null),
            edbV1Id: Value(i.media),
          );
          b.insert(_db.exercises, row, onConflict: DoUpdate((_) => row.copyWith(isFavorite: const Value.absent(), notes: const Value.absent())));
        }
      });

      // 3. old ids → v2 ids.
      final remap = <String, String>{
        for (final e in idMap.entries)
          if (e.key != e.value && before.containsKey(e.key) && LibraryMeta.of(e.value) != null) e.key: e.value,
      };
      for (final e in remap.entries) {
        remapped.add(await _moveRows(e.key, e.value, before[e.key]!.name));
      }
      await _rekeySettings(remap);

      // 4. what is left of the old library.
      final referenced = await _referencedIds();
      for (final row in before.values) {
        if (LibraryMeta.of(row.id) != null || remap.containsKey(row.id)) continue;
        final keep = row.isCustom || row.isFavorite || referenced.contains(row.id);
        if (keep) {
          // No faithful v2 entry: the exercise stays, with its history, as a custom (silhouette; no photos of real people).
          await (_db.update(_db.exercises)..where((t) => t.id.equals(row.id))).write(const ExercisesCompanion(
            isCustom: Value(true),
            source: Value('custom'),
            images: Value('[]'),
            extraImages: Value('[]'),
            credit: Value(null),
            edbV1Id: Value(null),
          ));
          if (!row.isCustom) toCustom.add((id: row.id, name: row.name));
        } else {
          await _deleteExercise(row.id);
          removed++;
        }
      }
      // Media rows of customs: their own pick never applies (silhouette).
      for (final c in toCustom) {
        await _db.customUpdate('DELETE FROM media_matches WHERE exercise_id = ?', variables: [Variable.withString(c.id)], updates: {_db.mediaMatches});
      }

      // 5. routine customs a fresh install needs.
      for (final c in LibraryMeta.customs) {
        final n = await _db.into(_db.exercises).insert(
              ExercisesCompanion.insert(
                id: c.id,
                name: c.name,
                primaryMuscles: Value(jsonEncode(c.primary)),
                secondaryMuscles: Value(jsonEncode(c.secondary)),
                equipment: Value(c.equipment),
                mechanic: Value(c.mechanic),
                category: const Value('strength'),
                isCustom: const Value(true),
                source: const Value('custom'),
              ),
              mode: InsertMode.insertOrIgnore,
            );
        if (n > 0 && !before.containsKey(c.id)) seeded++;
      }

      await _db.putSetting(versionKey, '${LibraryMeta.version}');
      if (remapped.isNotEmpty || toCustom.isNotEmpty || removed > 0) {
        final old = jsonDecode(await _db.getSetting(logKey) ?? '[]') as List<dynamic>;
        await _db.putSetting(
          logKey,
          jsonEncode([
            ...old,
            {
              'at': (now ?? DateTime.now()).toIso8601String(),
              'library_version': LibraryMeta.version,
              'remapped': [for (final r in remapped) r.toJson()],
              'to_custom': [for (final c in toCustom) {'id': c.id, 'name': c.name}],
              'removed': removed,
            },
          ]),
        );
      }
    });
    return LibraryInstallResult(
      remapped: remapped,
      toCustom: toCustom,
      removed: removed,
      libraryRows: LibraryMeta.items.length,
      customsSeeded: seeded,
      backupWritten: backupWritten,
    );
  }

  Future<LibraryRemap> _moveRows(String from, String to, String fromName) async {
    final f = Variable.withString(from), t = Variable.withString(to);
    final hist = await _count('session_exercises', from);
    final routine = await _count('routine_exercises', from);
    // What the logs called it stays: rows without their own name keep the old one.
    for (final table in const ['session_exercises', 'routine_exercises']) {
      await _db.customUpdate('UPDATE $table SET display_name = ? WHERE exercise_id = ? AND display_name IS NULL',
          variables: [Variable.withString(fromName), f]);
    }
    for (final table in const ['session_exercises', 'routine_exercises', 'ego_freezes']) {
      await _db.customUpdate('UPDATE $table SET exercise_id = ? WHERE exercise_id = ?', variables: [t, f]);
    }
    // One row per exercise: the survivor's own row wins.
    for (final table in const ['pinned_videos', 'edb_v2_maps']) {
      await _db.customUpdate('UPDATE OR IGNORE $table SET exercise_id = ? WHERE exercise_id = ?', variables: [t, f]);
    }
    final old = await (_db.select(_db.exercises)..where((x) => x.id.equals(from))).getSingle();
    final now = await (_db.select(_db.exercises)..where((x) => x.id.equals(to))).getSingle();
    await (_db.update(_db.exercises)..where((x) => x.id.equals(to))).write(ExercisesCompanion(
      isFavorite: Value(now.isFavorite || old.isFavorite),
      notes: (now.notes ?? '').isEmpty && (old.notes ?? '').isNotEmpty ? Value(old.notes) : const Value.absent(),
    ));
    await _deleteExercise(from);
    return LibraryRemap(from: from, to: to, fromName: fromName, toName: now.name, historyRows: hist, routineRows: routine);
  }

  Future<void> _deleteExercise(String id) async {
    final v = Variable.withString(id);
    for (final table in const ['media_matches', 'pinned_videos', 'edb_v2_maps']) {
      await _db.customUpdate('DELETE FROM $table WHERE exercise_id = ?', variables: [v]);
    }
    await _db.customUpdate('DELETE FROM exercises WHERE id = ?', variables: [v], updates: {_db.exercises});
  }

  Future<int> _count(String table, String id) async =>
      (await _db.customSelect('SELECT COUNT(*) AS n FROM $table WHERE exercise_id = ?', variables: [Variable.withString(id)]).getSingle()).read<int>('n');

  /// Every exercise id that history, routines, flags, videos or settings point to.
  Future<Set<String>> _referencedIds() async {
    final out = <String>{};
    for (final table in const ['session_exercises', 'routine_exercises', 'ego_freezes', 'pinned_videos']) {
      for (final r in await _db.customSelect('SELECT DISTINCT exercise_id AS id FROM $table').get()) {
        out.add(r.read<String>('id'));
      }
    }
    for (final r in await _db.customSelect("SELECT exercise_id AS id FROM edb_v2_maps WHERE status = 'confirmed'").get()) {
      out.add(r.read<String>('id'));
    }
    for (final key in exerciseKeyedSettings) {
      final raw = await _db.getSetting(key);
      if (raw == null || raw.isEmpty) continue;
      final v = jsonDecode(raw);
      out.addAll([for (final k in v is Map ? v.keys : v as List) '$k']);
    }
    final gym = await _db.getSetting(GymEquipment.key);
    if (gym != null && gym.isNotEmpty) {
      final g = jsonDecode(gym) as Map<String, dynamic>;
      for (final k in gymExerciseMaps) {
        out.addAll(((g[k] as Map<String, dynamic>?) ?? const {}).keys);
      }
    }
    return out;
  }

  /// Rekeys every exercise-keyed setting at once. When both the old and the new id have a value, the survivor's own wins.
  Future<void> _rekeySettings(Map<String, String> remap) async {
    if (remap.isEmpty) return;
    Map<String, dynamic> rekeyMap(Map<String, dynamic> m) {
      final out = <String, dynamic>{
        for (final e in m.entries)
          if (!remap.containsKey(e.key)) e.key: e.value,
      };
      for (final e in m.entries) {
        final to = remap[e.key];
        if (to != null) out.putIfAbsent(to, () => e.value);
      }
      return out;
    }

    for (final key in exerciseKeyedSettings) {
      final raw = await _db.getSetting(key);
      if (raw == null || raw.isEmpty) continue;
      final v = jsonDecode(raw);
      final next = v is Map<String, dynamic> ? rekeyMap(v) : ({for (final id in v as List) remap[id] ?? id}.toList()..sort());
      final encoded = jsonEncode(next);
      if (encoded != raw) await _db.putSetting(key, encoded);
    }
    final gym = await _db.getSetting(GymEquipment.key);
    if (gym != null && gym.isNotEmpty) {
      final g = jsonDecode(gym) as Map<String, dynamic>;
      for (final k in gymExerciseMaps) {
        final m = g[k] as Map<String, dynamic>?;
        if (m != null) g[k] = rekeyMap(m);
      }
      final encoded = jsonEncode(g);
      if (encoded != gym) await _db.putSetting(GymEquipment.key, encoded);
    }
  }
}
