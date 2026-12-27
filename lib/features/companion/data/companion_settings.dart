import '../../../core/db/database.dart';
import '../domain/companion.dart';
import '../rig/mascot_pose.dart';

/// Settings → Spotter, stored in the `app_settings` key/value table.
class CompanionSettings {
  const CompanionSettings({
    this.enabled = true,
    this.character = MascotConcept.blob,
    this.frequency = CompanionFrequency.normal,
    this.mutedSessionId,
  });

  final bool enabled;
  final MascotConcept character;
  final CompanionFrequency frequency;

  /// The workout Spotter is muted for ("Mute during this workout", or a long-press on the bubble).
  final int? mutedSessionId;

  static const kEnabled = 'spotter_enabled';
  static const kCharacter = 'spotter_character';
  static const kFrequency = 'spotter_frequency';
  static const kMutedSession = 'spotter_muted_session';

  bool mutedFor(int? sessionId) => sessionId != null && mutedSessionId == sessionId;

  factory CompanionSettings.fromMap(Map<String, String> m) => CompanionSettings(
        enabled: m[kEnabled] != 'false',
        character: MascotConcept.values.where((c) => c.name == m[kCharacter]).firstOrNull ?? MascotConcept.blob,
        frequency: CompanionFrequency.fromName(m[kFrequency]),
        mutedSessionId: int.tryParse(m[kMutedSession] ?? ''),
      );

  /// Value equality: unrelated settings rows changing must not look like new Spotter settings.
  @override
  bool operator ==(Object other) =>
      other is CompanionSettings &&
      other.enabled == enabled &&
      other.character == character &&
      other.frequency == frequency &&
      other.mutedSessionId == mutedSessionId;

  @override
  int get hashCode => Object.hash(enabled, character, frequency, mutedSessionId);
}

class CompanionSettingsController {
  CompanionSettingsController(this._db);
  final AppDatabase _db;

  Future<void> setEnabled(bool v) => _db.putSetting(CompanionSettings.kEnabled, '$v');
  Future<void> setCharacter(MascotConcept c) => _db.putSetting(CompanionSettings.kCharacter, c.name);
  Future<void> setFrequency(CompanionFrequency f) => _db.putSetting(CompanionSettings.kFrequency, f.name);

  /// Mute for workout [sessionId]; null unmutes.
  Future<void> setMutedSession(int? sessionId) =>
      sessionId == null ? _db.deleteSetting(CompanionSettings.kMutedSession) : _db.putSetting(CompanionSettings.kMutedSession, '$sessionId');
}
