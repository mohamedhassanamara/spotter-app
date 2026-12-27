import 'dart:convert';

import '../../../core/db/database.dart';
import '../domain/cardio_config.dart';
import '../domain/vo2_norms.dart';

/// User-editable cardio settings, stored in the `app_settings` key/value table.
class CardioSettings {
  const CardioSettings({
    this.manualMaxHr,
    this.bikeOffsetBpm = CardioConfig.defaultBikeOffsetBpm,
    this.ageOverride,
    this.sexOverride,
    this.skippedKeys = const {},
    this.enginePeakPosition,
    this.engineSeenPosition,
  });
  final int? manualMaxHr;
  final double bikeOffsetBpm;

  /// From the questionnaire when Health has no date of birth / biological sex.
  final int? ageOverride;
  final BiologicalSex? sexOverride;

  /// Planned sessions (by key) skipped on purpose: they no longer show as still to do.
  final Set<String> skippedKeys;

  /// Highest Engine position reached, and the one the user was last shown (for the rank-up moment).
  final double? enginePeakPosition;
  final double? engineSeenPosition;

  static const kManualMaxHr = 'cardio_max_hr_manual';
  static const kBikeOffset = 'cardio_bike_offset';
  static const kAge = 'cardio_age';
  static const kSex = 'cardio_sex';
  static const kSkipped = 'cardio_skipped_keys';
  static const kEnginePeak = 'engine_peak_position';
  static const kEngineSeen = 'engine_seen_position';

  /// Value equality: an unrelated settings row changing must not look like a new CardioSettings (it would restart every provider
  /// built on it: the zones, the plan, today's card).
  @override
  bool operator ==(Object other) =>
      other is CardioSettings &&
      other.manualMaxHr == manualMaxHr &&
      other.bikeOffsetBpm == bikeOffsetBpm &&
      other.ageOverride == ageOverride &&
      other.sexOverride == sexOverride &&
      other.skippedKeys.length == skippedKeys.length &&
      other.skippedKeys.containsAll(skippedKeys) &&
      other.enginePeakPosition == enginePeakPosition &&
      other.engineSeenPosition == engineSeenPosition;

  @override
  int get hashCode => Object.hash(manualMaxHr, bikeOffsetBpm, ageOverride, sexOverride, skippedKeys.length, enginePeakPosition, engineSeenPosition);

  factory CardioSettings.fromMap(Map<String, String> m) => CardioSettings(
        manualMaxHr: int.tryParse(m[kManualMaxHr] ?? ''),
        bikeOffsetBpm: double.tryParse(m[kBikeOffset] ?? '') ?? CardioConfig.defaultBikeOffsetBpm,
        ageOverride: int.tryParse(m[kAge] ?? ''),
        skippedKeys: _decodeKeys(m[kSkipped]),
        enginePeakPosition: double.tryParse(m[kEnginePeak] ?? ''),
        engineSeenPosition: double.tryParse(m[kEngineSeen] ?? ''),
        sexOverride: m[kSex] == null ? null : BiologicalSex.values.where((s) => s.name == m[kSex]).firstOrNull,
      );
}

Set<String> _decodeKeys(String? raw) {
  if (raw == null || raw.isEmpty) return const {};
  try {
    return (jsonDecode(raw) as List<Object?>).cast<String>().toSet();
  } catch (_) {
    return const {};
  }
}

class CardioSettingsController {
  CardioSettingsController(this._db);
  final AppDatabase _db;

  /// Null clears the override (back to automatic).
  Future<void> setManualMaxHr(int? bpm) =>
      bpm == null ? _db.deleteSetting(CardioSettings.kManualMaxHr) : _db.putSetting(CardioSettings.kManualMaxHr, '${bpm.clamp(120, 230)}');

  Future<void> setBikeOffset(double bpm) => _db.putSetting(CardioSettings.kBikeOffset, '${bpm.clamp(0, 20)}');
  Future<void> setAge(int age) => _db.putSetting(CardioSettings.kAge, '$age');
  Future<void> setSex(BiologicalSex s) => _db.putSetting(CardioSettings.kSex, s.name);

  Future<void> setEnginePeak(double v) => _db.putSetting(CardioSettings.kEnginePeak, '$v');
  Future<void> setEngineSeen(double v) => _db.putSetting(CardioSettings.kEngineSeen, '$v');

  /// "Skip it": the session is dropped from the week on purpose (adaptation counts it as missed).
  Future<void> skipSession(String key) async {
    final cur = _decodeKeys(await _db.getSetting(CardioSettings.kSkipped)).toSet()..add(key);
    await _db.putSetting(CardioSettings.kSkipped, jsonEncode(cur.toList()));
  }

  Future<void> unskipSession(String key) async {
    final cur = _decodeKeys(await _db.getSetting(CardioSettings.kSkipped)).toSet()..remove(key);
    await _db.putSetting(CardioSettings.kSkipped, jsonEncode(cur.toList()));
  }
}
