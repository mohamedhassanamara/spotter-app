import 'dart:convert';

import 'package:flutter/foundation.dart' show mapEquals;

import '../../../core/db/database.dart';
import '../domain/leg_days.dart';
import '../domain/cardio_config.dart';
import '../domain/vo2_norms.dart';

/// How the live session screen rotates (only that screen): locked to portrait or landscape, or following the device.
enum LiveOrientation {
  portrait('Portrait'),
  landscape('Landscape'),
  auto('Auto');

  const LiveOrientation(this.label);
  final String label;
}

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
    this.cueSound = true,
    this.cueHaptics = true,
    this.keepAwake = true,
    this.bigText = false,
    this.hrOverlay = false,
    this.orientation = LiveOrientation.portrait,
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

  /// Audio cues and haptics for step changes (the live screen).
  final bool cueSound;
  final bool cueHaptics;

  /// The screen stays on during a session (default on), the larger heart-rate and timer layout, and the debug overlay with the Health sync delay.
  final bool keepAwake;
  final bool bigText;
  final bool hrOverlay;

  /// The live session screen's rotation (remembered for next time).
  final LiveOrientation orientation;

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
  static const kCueSound = 'cardio_cue_sound';
  static const kCueHaptics = 'cardio_cue_haptics';
  static const kKeepAwake = 'cardio_keep_awake';
  static const kBigText = 'cardio_big_text';
  static const kHrOverlay = 'cardio_hr_overlay';
  static const kOrientation = 'cardio_live_orientation';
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
      other.cueSound == cueSound &&
      other.cueHaptics == cueHaptics &&
      other.keepAwake == keepAwake &&
      other.bigText == bigText &&
      other.hrOverlay == hrOverlay &&
      other.orientation == orientation &&
      other.enginePeakPosition == enginePeakPosition &&
      other.engineSeenPosition == engineSeenPosition;

  @override
  int get hashCode => Object.hash(manualMaxHr, bikeOffsetBpm, ageOverride, sexOverride, guideSeen, legThreshold, Object.hashAll(legOverrides.entries.map((e) => Object.hash(e.key, e.value))), cueSound, cueHaptics, keepAwake, bigText, hrOverlay, orientation, enginePeakPosition, engineSeenPosition);

  static String dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  factory CardioSettings.fromMap(Map<String, String> m) => CardioSettings(
        manualMaxHr: int.tryParse(m[kManualMaxHr] ?? ''),
        bikeOffsetBpm: double.tryParse(m[kBikeOffset] ?? '') ?? CardioConfig.defaultBikeOffsetBpm,
        ageOverride: int.tryParse(m[kAge] ?? ''),
        guideSeen: m[kGuideSeen] == 'true',
        legThreshold: double.tryParse(m[kLegThreshold] ?? '') ?? defaultLegSetThreshold,
        legOverrides: _decodeOverrides(m[kLegOverrides]),
        cueSound: m[kCueSound] != 'false',
        cueHaptics: m[kCueHaptics] != 'false',
        keepAwake: m[kKeepAwake] != 'false',
        bigText: m[kBigText] == 'true',
        hrOverlay: m[kHrOverlay] == 'true',
        orientation: LiveOrientation.values.where((o) => o.name == m[kOrientation]).firstOrNull ?? LiveOrientation.portrait,
        enginePeakPosition: double.tryParse(m[kEnginePeak] ?? ''),
        engineSeenPosition: double.tryParse(m[kEngineSeen] ?? ''),
        sexOverride: m[kSex] == null ? null : BiologicalSex.values.where((s) => s.name == m[kSex]).firstOrNull,
      );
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

  Future<void> setCueSound(bool v) => _db.putSetting(CardioSettings.kCueSound, '$v');
  Future<void> setCueHaptics(bool v) => _db.putSetting(CardioSettings.kCueHaptics, '$v');
  Future<void> setEnginePeak(double v) => _db.putSetting(CardioSettings.kEnginePeak, '$v');
  Future<void> setEngineSeen(double v) => _db.putSetting(CardioSettings.kEngineSeen, '$v');
  Future<void> setKeepAwake(bool v) => _db.putSetting(CardioSettings.kKeepAwake, '$v');
  Future<void> setBigText(bool v) => _db.putSetting(CardioSettings.kBigText, '$v');
  Future<void> setHrOverlay(bool v) => _db.putSetting(CardioSettings.kHrOverlay, '$v');
  Future<void> setOrientation(LiveOrientation v) => _db.putSetting(CardioSettings.kOrientation, v.name);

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
