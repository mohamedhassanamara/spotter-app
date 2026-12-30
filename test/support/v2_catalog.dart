// The exercise catalogue as a fresh v2 install has it, read straight from the bundled assets: every library entry
// (assets/library/library.json) plus the custom exercises my routines need (its `customs`). For pure tests that used to
// read the deleted assets/exercises.json.
import 'dart:convert';
import 'dart:io';

import 'package:spotter/features/library/domain/exercise_info.dart';
import 'package:spotter/features/library/domain/v2/library_meta.dart';

final Map<String, dynamic> _library = jsonDecode(File(LibraryMeta.assetPath).readAsStringSync()) as Map<String, dynamic>;

/// The raw library entries.
List<Map<String, dynamic>> get libraryEntries => (_library['exercises'] as List<dynamic>).cast<Map<String, dynamic>>();

/// Loads [LibraryMeta] from the asset (load types, other names), as the app does at start.
void loadLibraryMeta() => LibraryMeta.load(File(LibraryMeta.assetPath).readAsStringSync());

ExerciseInfo _info(Map<String, dynamic> e, {required bool custom}) => ExerciseInfo(
      id: e['id'] as String,
      name: e['name'] as String,
      primaryMuscles: ((e['primary'] as List<dynamic>?) ?? const []).cast<String>(),
      secondaryMuscles: ((e['secondary'] as List<dynamic>?) ?? const []).cast<String>(),
      equipment: e['equipment'] as String?,
      level: null,
      mechanic: e['mechanic'] as String?,
      category: null,
      instructions: ((e['instructions'] as List<dynamic>?) ?? const []).cast<String>(),
      images: const [],
      isCustom: custom,
      isFavorite: false,
      notes: null,
    );

/// id → exercise, library entries and the bundled customs.
Map<String, ExerciseInfo> v2Catalog() => {
      for (final e in libraryEntries) e['id'] as String: _info(e, custom: false),
      for (final e in (_library['customs'] as List<dynamic>).cast<Map<String, dynamic>>()) e['id'] as String: _info(e, custom: true),
    };
