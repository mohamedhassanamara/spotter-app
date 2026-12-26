import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'db/database.dart';
import 'domain/equipment.dart';
import 'domain/weight_step.dart';
import 'domain/training.dart';
import 'settings/app_settings.dart';
import 'domain/gym.dart';
import 'domain/units.dart';

/// The single database instance; overridden in `main()` (and in tests with an in-memory DB).
final databaseProvider = Provider<AppDatabase>((ref) => throw UnimplementedError('databaseProvider must be overridden'));

/// Wall clock, overridable in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final settingsProvider = StreamProvider<SettingsModel>((ref) {
  final db = ref.watch(databaseProvider);
  return db.watchSettings().map(SettingsModel.fromMap);
});

/// Latest settings, falling back to defaults while the stream is loading.
final currentSettingsProvider = Provider<SettingsModel>((ref) {
  return ref.watch(settingsProvider).value ?? const SettingsModel();
});

final settingsControllerProvider = Provider<SettingsController>((ref) => SettingsController(ref.watch(databaseProvider)));

class SettingsController {
  SettingsController(this._db);
  final AppDatabase _db;

  Future<void> setOnboarded(bool v) => _db.putSetting(SettingsModel.kOnboarded, '$v');
  /// Shows and takes weights in [unit]. A gym that was never changed becomes the usual gym of that unit (45 lb bar, 5 lb dumbbells);
  /// one that was set up by hand stays as it is. Nothing logged changes: it is all stored in kg.
  Future<void> setWeightUnit(WeightUnit unit) => _db.transaction(() async {
        final lb = unit == WeightUnit.lb;
        final gym = GymEquipment.decode(await _db.getSetting(GymEquipment.key));
        final (old, now) = lb ? (GymEquipment.defaults, GymEquipment.poundDefaults) : (GymEquipment.poundDefaults, GymEquipment.defaults);
        if (gym.sameGymAs(old)) await _db.putSetting(GymEquipment.key, gym.withGymOf(now).encode());
        final inc = SettingsModel.encodeIncrements(lb ? Increments.defaults : Increments.pounds);
        final has = await _db.getSetting(SettingsModel.kIncrements);
        if (has == inc || (lb && has == null)) await _db.putSetting(SettingsModel.kIncrements, SettingsModel.encodeIncrements(lb ? Increments.pounds : Increments.defaults));
        Units.weight = unit;
        await _db.putSetting(SettingsModel.kWeightUnit, unit.name);
      });
  Future<void> setSounds(bool v) => _db.putSetting(SettingsModel.kSounds, '$v');
  Future<void> setStreakReminder(bool v) => _db.putSetting(SettingsModel.kStreakReminder, '$v');
  Future<void> setIncrement(Increments current, EquipmentKind kind, double v) =>
      _db.putSetting(SettingsModel.kIncrements, SettingsModel.encodeIncrements(current.copyWith(kind, v)));
  /// Stores [stepKg] as [exerciseId]'s keypad step; null clears it (back to the equipment default).
  Future<void> setExerciseStep(String exerciseId, double? stepKg) async {
    final m = {...decodeExerciseSteps(await _db.getSetting(SettingsModel.kExerciseSteps))};
    if (stepKg == null || stepKg <= 0) {
      m.remove(exerciseId);
    } else {
      m[exerciseId] = stepKg;
    }
    await _db.putSetting(SettingsModel.kExerciseSteps, encodeExerciseSteps(m));
  }

  /// The movement pattern chosen for [exerciseId] (null = automatic, from its primary muscle).
  Future<void> setExercisePattern(String exerciseId, String? pattern) async {
    final m = {...SettingsModel.decodePatterns(await _db.getSetting(SettingsModel.kExercisePatterns))};
    if (pattern == null) {
      m.remove(exerciseId);
    } else {
      m[exerciseId] = pattern;
    }
    await _db.putSetting(SettingsModel.kExercisePatterns, jsonEncode(m));
  }

  Future<void> setCompoundRange(RepRange r) => _db.putSetting(SettingsModel.kCompoundRange, SettingsModel.encodeRange(r));
  Future<void> setIsolationRange(RepRange r) => _db.putSetting(SettingsModel.kIsolationRange, SettingsModel.encodeRange(r));
  Future<void> setDefaultRir(int v) => _db.putSetting(SettingsModel.kDefaultRir, '${v.clamp(0, 5)}');
  Future<void> setRestCompound(int s) => _db.putSetting(SettingsModel.kRestCompound, '$s');
  Future<void> setRestIsolation(int s) => _db.putSetting(SettingsModel.kRestIsolation, '$s');
  Future<void> setUseFakeHealth(bool v) => _db.putSetting(SettingsModel.kFakeHealth, '$v');
  Future<void> setHealthRequested(bool v) => _db.putSetting(SettingsModel.kHealthRequested, '$v');

  Future<void> setRestTimer(DateTime? endsAt, int? totalSeconds) async {
    if (endsAt == null) {
      await _db.deleteSetting(SettingsModel.kRestEndsAt);
      await _db.deleteSetting(SettingsModel.kRestTotal);
    } else {
      await _db.putSetting(SettingsModel.kRestEndsAt, endsAt.toIso8601String());
      await _db.putSetting(SettingsModel.kRestTotal, '${totalSeconds ?? 0}');
    }
  }
}
