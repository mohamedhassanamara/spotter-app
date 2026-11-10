import 'dart:convert';

import 'package:flutter/foundation.dart' show mapEquals;

import '../../../core/db/database.dart';
import '../domain/leg_days.dart';
import '../domain/cardio_config.dart';
import '../domain/vo2_norms.dart';

/// User-editable cardio settings, stored in the `app_settings` key/value table.
class CardioSettings {
  const CardioSettings({
    this.manualMaxHr,
    this.bikeOffsetBpm = CardioConfig.defaultBikeOffsetBpm,
    this.ageOverride,
    this.sexOverride,
    this.guideSeen = false,
    this.legThreshold = defaultLegSetThreshold,
    this.legOverrides = const {},
    this.skippedKeys = const {},
    this.removeAfterLinking = false,
    this.enginePeakPosition,
    this.engineSeenPosition,
  });
  final int? manualMaxHr;
  final double bikeOffsetBpm;

  /// From the questionnaire when Health has no date of birth / biological sex.
  final int? ageOverride;
  final BiologicalSex? sexOverride;

  /// The one-time "How your plan works" explainer has been shown.
  final bool guideSeen;

  /// A routine with at least this many weighted leg sets is a leg day (editable in Settings).
  final double legThreshold;

  /// One-tap corrections: 'yyyy-MM-dd' → true ("doing legs") / false ("not doing legs").
  final Map<String, bool> legOverrides;

  /// Planned sessions (by key) skipped on purpose: they no longer show as still to do.
  final Set<String> skippedKeys;

  /// Settings → Cardio → "Remove from Watch after linking" (off by default: the person deletes the workout themselves).
  final bool removeAfterLinking;




  /// Highest Engine position reached, and the one the user was last shown (for the rank-up moment).
  final double? enginePeakPosition;
  final double? engineSeenPosition;

  static const kManualMaxHr = 'cardio_max_hr_manual';
  static const kBikeOffset = 'cardio_bike_offset';
  static const kAge = 'cardio_age';
  static const kSex = 'cardio_sex';
  static const kGuideSeen = 'cardio_guide_seen';
  static const kLegThreshold = 'cardio_leg_threshold';
  static const kLegOverrides = 'cardio_leg_overrides';
  static const kSkipped = 'cardio_skipped_keys';
  static const kRemoveAfterLinking = 'cardio_remove_after_linking';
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
      other.guideSeen == guideSeen &&
      other.legThreshold == legThreshold &&
      mapEquals(other.legOverrides, legOverrides) &&
      other.removeAfterLinking == removeAfterLinking &&
      other.skippedKeys.length == skippedKeys.length &&
      other.skippedKeys.containsAll(skippedKeys) &&
      other.enginePeakPosition == enginePeakPosition &&
      other.engineSeenPosition == engineSeenPosition;

  @override
  int get hashCode => Object.hash(manualMaxHr, bikeOffsetBpm, ageOverride, sexOverride, guideSeen, legThreshold, Object.hashAll(legOverrides.entries.map((e) => Object.hash(e.key, e.value))), skippedKeys.length, removeAfterLinking, enginePeakPosition, engineSeenPosition);

  static String dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  factory CardioSettings.fromMap(Map<String, String> m) => CardioSettings(
        manualMaxHr: int.tryParse(m[kManualMaxHr] ?? ''),
        bikeOffsetBpm: double.tryParse(m[kBikeOffset] ?? '') ?? CardioConfig.defaultBikeOffsetBpm,
        ageOverride: int.tryParse(m[kAge] ?? ''),
        guideSeen: m[kGuideSeen] == 'true',
        legThreshold: double.tryParse(m[kLegThreshold] ?? '') ?? defaultLegSetThreshold,
        legOverrides: _decodeOverrides(m[kLegOverrides]),
        skippedKeys: _decodeKeys(m[kSkipped]),
        removeAfterLinking: m[kRemoveAfterLinking] == 'true',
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

Map<String, bool> _decodeOverrides(String? raw) {
  if (raw == null || raw.isEmpty) return const {};
  try {
    return {for (final e in (jsonDecode(raw) as Map<String, Object?>).entries) e.key: e.value == true};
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
  Future<void> setGuideSeen() => _db.putSetting(CardioSettings.kGuideSeen, 'true');

  Future<void> setEnginePeak(double v) => _db.putSetting(CardioSettings.kEnginePeak, '$v');
  Future<void> setEngineSeen(double v) => _db.putSetting(CardioSettings.kEngineSeen, '$v');

  Future<void> setRemoveAfterLinking(bool v) => _db.putSetting(CardioSettings.kRemoveAfterLinking, '$v');

  /// "Skip it": the session is dropped from the week on purpose (adaptation counts it as missed).
  Future<void> skipSession(String key) async {
    final cur = _decodeKeys(await _db.getSetting(CardioSettings.kSkipped)).toSet()..add(key);
    await _db.putSetting(CardioSettings.kSkipped, jsonEncode(cur.toList()));
  }

  Future<void> unskipSession(String key) async {
    final cur = _decodeKeys(await _db.getSetting(CardioSettings.kSkipped)).toSet()..remove(key);
    await _db.putSetting(CardioSettings.kSkipped, jsonEncode(cur.toList()));
  }

  Future<void> setLegThreshold(double v) => _db.putSetting(CardioSettings.kLegThreshold, '${v.clamp(1, 40)}');

  /// [isLeg] null clears the correction for [day].
  Future<void> setLegOverride(DateTime day, bool? isLeg) async {
    final cur = {..._decodeOverrides(await _db.getSetting(CardioSettings.kLegOverrides))};
    final key = CardioSettings.dayKey(day);
    if (isLeg == null) {
      cur.remove(key);
    } else {
      cur[key] = isLeg;
    }
    // Keep it small: corrections older than two weeks are of no use.
    final cutoff = CardioSettings.dayKey(day.subtract(const Duration(days: 14)));
    cur.removeWhere((k, _) => k.compareTo(cutoff) < 0);
    await _db.putSetting(CardioSettings.kLegOverrides, jsonEncode(cur));
  }
}
