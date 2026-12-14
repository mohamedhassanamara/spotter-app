import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../../core/db/database.dart';
import '../domain/exercise_info.dart';
import '../domain/v2/library_meta.dart';
import 'library_installer.dart';

/// The exercise catalogue: library v2 (assets/library/library.json, see [LibraryInstaller]) plus custom exercises.
class ExerciseRepository {
  ExerciseRepository(this._db);
  final AppDatabase _db;

  /// Loads the bundled library (with this device's Library review fixes) and installs or migrates it when its version changed.
  /// Favourites and custom exercises are preserved; history only ever changes the exercise id it points to.
  Future<LibraryInstallResult?> ensureSeeded({String? libraryJson, String? idMapJson}) async {
    await loadLibraryMeta(_db, libraryJson: libraryJson);
    final idMap = parseIdMap(idMapJson ?? await rootBundle.loadString(LibraryMeta.idMapPath));
    return LibraryInstaller(_db).ensureInstalled(idMap: idMap);
  }

  /// [LibraryMeta] from the asset (or [libraryJson]) and the fixes saved on this device.
  static Future<void> loadLibraryMeta(AppDatabase db, {String? libraryJson, bool force = false}) async {
    if (LibraryMeta.isLoaded && !force && libraryJson == null) return;
    final saved = await db.getSetting(LibraryMeta.fixesKey);
    LibraryMeta.load(libraryJson ?? await rootBundle.loadString(LibraryMeta.assetPath),
        fixes: LibraryFix.parseAll(saved), borrowed: LibraryFix.parseBorrowed(saved));
  }

  static List<String> _list(String raw) => (jsonDecode(raw) as List<dynamic>).cast<String>();

  static ExerciseInfo toInfo(Exercise e) => ExerciseInfo(
        id: e.id,
        name: e.name,
        primaryMuscles: _list(e.primaryMuscles),
        secondaryMuscles: _list(e.secondaryMuscles),
        equipment: e.equipment,
        level: e.level,
        mechanic: e.mechanic,
        category: e.category,
        instructions: _list(e.instructions),
        images: _list(e.images),
        isCustom: e.isCustom,
        isFavorite: e.isFavorite,
        notes: e.notes,
        extraImages: _list(e.extraImages),
        source: e.isCustom ? 'custom' : e.source,
        edbV1Id: e.edbV1Id,
        credits: e.credit == null ? const [] : (jsonDecode(e.credit!) as List<dynamic>).cast<Map<String, dynamic>>(),
      );

  /// The whole catalogue keyed by id; updates on favorite toggles and custom exercise edits.
  Stream<Map<String, ExerciseInfo>> watchCatalog() => (_db.select(_db.exercises)
        ..orderBy([(t) => OrderingTerm.asc(t.name)]))
      .watch()
      .map((rows) => {for (final r in rows) r.id: toInfo(r)});

  Future<ExerciseInfo?> byId(String id) async {
    final row = await (_db.select(_db.exercises)..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : toInfo(row);
  }

  Future<void> setFavorite(String id, bool favorite) =>
      (_db.update(_db.exercises)..where((t) => t.id.equals(id))).write(ExercisesCompanion(isFavorite: Value(favorite)));

  Future<String> createCustom({
    required String name,
    required List<String> primaryMuscles,
    required List<String> secondaryMuscles,
    required String? equipment,
    required bool compound,
    String? notes,
  }) async {
    final id = 'custom_${DateTime.now().microsecondsSinceEpoch}';
    await _db.into(_db.exercises).insert(ExercisesCompanion.insert(
          id: id,
          name: name.trim(),
          primaryMuscles: Value(jsonEncode(primaryMuscles)),
          secondaryMuscles: Value(jsonEncode(secondaryMuscles)),
          equipment: Value(equipment),
          mechanic: Value(compound ? 'compound' : 'isolation'),
          category: const Value('strength'),
          isCustom: const Value(true),
          notes: Value(notes?.trim().isEmpty ?? true ? null : notes!.trim()),
        ));
    return id;
  }

  Future<void> updateCustom(
    String id, {
    required String name,
    required List<String> primaryMuscles,
    required List<String> secondaryMuscles,
    required String? equipment,
    required bool compound,
    String? notes,
  }) =>
      (_db.update(_db.exercises)..where((t) => t.id.equals(id) & t.isCustom.equals(true))).write(ExercisesCompanion(
        name: Value(name.trim()),
        primaryMuscles: Value(jsonEncode(primaryMuscles)),
        secondaryMuscles: Value(jsonEncode(secondaryMuscles)),
        equipment: Value(equipment),
        mechanic: Value(compound ? 'compound' : 'isolation'),
        notes: Value(notes?.trim().isEmpty ?? true ? null : notes!.trim()),
      ));

  /// Custom exercises can only be deleted when they've never been used.
  Future<bool> deleteCustomIfUnused(String id) async {
    final usedInSessions = await (_db.select(_db.sessionExercises)..where((t) => t.exerciseId.equals(id))..limit(1)).get();
    final usedInRoutines = await (_db.select(_db.routineExercises)..where((t) => t.exerciseId.equals(id))..limit(1)).get();
    if (usedInSessions.isNotEmpty || usedInRoutines.isNotEmpty) return false;
    await (_db.delete(_db.exercises)..where((t) => t.id.equals(id) & t.isCustom.equals(true))).go();
    return true;
  }
}
