import '../../../core/db/database.dart';
import '../domain/vo2_norms.dart';

/// User-editable cardio settings, stored in the `app_settings` key/value table.
class CardioSettings {
  const CardioSettings({this.manualMaxHr, this.ageOverride, this.sexOverride, this.enginePeakPosition, this.engineSeenPosition});
  final int? manualMaxHr;

  /// Used when Health has no date of birth / biological sex.
  final int? ageOverride;
  final BiologicalSex? sexOverride;

  /// Highest Engine position reached, and the one the user was last shown (for the rank-up moment).
  final double? enginePeakPosition;
  final double? engineSeenPosition;

  static const kManualMaxHr = 'cardio_max_hr_manual';
  static const kAge = 'cardio_age';
  static const kSex = 'cardio_sex';
  static const kEnginePeak = 'engine_peak_position';
  static const kEngineSeen = 'engine_seen_position';

  /// Value equality: an unrelated settings row changing must not look like a new CardioSettings (it would restart every provider built on it).
  @override
  bool operator ==(Object other) =>
      other is CardioSettings &&
      other.manualMaxHr == manualMaxHr &&
      other.ageOverride == ageOverride &&
      other.sexOverride == sexOverride &&
      other.enginePeakPosition == enginePeakPosition &&
      other.engineSeenPosition == engineSeenPosition;

  @override
  int get hashCode => Object.hash(manualMaxHr, ageOverride, sexOverride, enginePeakPosition, engineSeenPosition);

  factory CardioSettings.fromMap(Map<String, String> m) => CardioSettings(
        manualMaxHr: int.tryParse(m[kManualMaxHr] ?? ''),
        ageOverride: int.tryParse(m[kAge] ?? ''),
        enginePeakPosition: double.tryParse(m[kEnginePeak] ?? ''),
        engineSeenPosition: double.tryParse(m[kEngineSeen] ?? ''),
        sexOverride: m[kSex] == null ? null : BiologicalSex.values.where((s) => s.name == m[kSex]).firstOrNull,
      );
}

class CardioSettingsController {
  CardioSettingsController(this._db);
  final AppDatabase _db;

  /// Null clears the override (back to automatic).
  Future<void> setManualMaxHr(int? bpm) =>
      bpm == null ? _db.deleteSetting(CardioSettings.kManualMaxHr) : _db.putSetting(CardioSettings.kManualMaxHr, '${bpm.clamp(120, 230)}');

  Future<void> setEnginePeak(double v) => _db.putSetting(CardioSettings.kEnginePeak, '$v');
  Future<void> setEngineSeen(double v) => _db.putSetting(CardioSettings.kEngineSeen, '$v');
}
