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
    this.guideSeen = false,
  });
  final int? manualMaxHr;
  final double bikeOffsetBpm;

  /// From the questionnaire when Health has no date of birth / biological sex.
  final int? ageOverride;
  final BiologicalSex? sexOverride;

  /// The one-time "How your plan works" explainer has been shown.
  final bool guideSeen;

  static const kManualMaxHr = 'cardio_max_hr_manual';
  static const kBikeOffset = 'cardio_bike_offset';
  static const kAge = 'cardio_age';
  static const kSex = 'cardio_sex';
  static const kGuideSeen = 'cardio_guide_seen';

  factory CardioSettings.fromMap(Map<String, String> m) => CardioSettings(
        manualMaxHr: int.tryParse(m[kManualMaxHr] ?? ''),
        bikeOffsetBpm: double.tryParse(m[kBikeOffset] ?? '') ?? CardioConfig.defaultBikeOffsetBpm,
        ageOverride: int.tryParse(m[kAge] ?? ''),
        guideSeen: m[kGuideSeen] == 'true',
        sexOverride: m[kSex] == null ? null : BiologicalSex.values.where((s) => s.name == m[kSex]).firstOrNull,
      );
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
}
