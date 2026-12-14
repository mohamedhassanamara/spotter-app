import '../../../core/db/database.dart';
import '../domain/companion.dart';
import '../rig/mascot_pose.dart';

/// Settings → Spotter, stored in the `app_settings` key/value table.
class CompanionSettings {
  const CompanionSettings({
    this.enabled = true,
    this.character = MascotConcept.blob,
    this.frequency = CompanionFrequency.normal,
    this.voiceOn = true,
    this.speakerAllowed = false,
    this.voiceId,
    this.volume = 1,
    this.mutedSessionId,
  });

  final bool enabled;
  final MascotConcept character;
  final CompanionFrequency frequency;

  /// Speak at all (through headphones unless [speakerAllowed]).
  final bool voiceOn;

  /// "Speak through the phone speaker" (off: no headphones means the text bubble and a haptic).
  final bool speakerAllowed;

  /// A chosen system voice; null = the best English voice installed.
  final String? voiceId;
  final double volume;

  /// The workout Spotter is muted for ("Mute during this workout", or a long-press on the bubble).
  final int? mutedSessionId;

  static const kEnabled = 'spotter_enabled';
  static const kCharacter = 'spotter_character';
  static const kFrequency = 'spotter_frequency';
  static const kVoiceOn = 'spotter_voice';
  static const kSpeaker = 'spotter_speaker';
  static const kVoiceId = 'spotter_voice_id';
  static const kVolume = 'spotter_volume';
  static const kMutedSession = 'spotter_muted_session';

  bool mutedFor(int? sessionId) => sessionId != null && mutedSessionId == sessionId;

  factory CompanionSettings.fromMap(Map<String, String> m) => CompanionSettings(
        enabled: m[kEnabled] != 'false',
        character: MascotConcept.values.where((c) => c.name == m[kCharacter]).firstOrNull ?? MascotConcept.blob,
        frequency: CompanionFrequency.fromName(m[kFrequency]),
        voiceOn: m[kVoiceOn] != 'false',
        speakerAllowed: m[kSpeaker] == 'true',
        voiceId: (m[kVoiceId] ?? '').isEmpty ? null : m[kVoiceId],
        volume: (double.tryParse(m[kVolume] ?? '') ?? 1).clamp(0.1, 1.0),
        mutedSessionId: int.tryParse(m[kMutedSession] ?? ''),
      );

  /// Value equality: unrelated settings rows changing must not look like new Spotter settings.
  @override
  bool operator ==(Object other) =>
      other is CompanionSettings &&
      other.enabled == enabled &&
      other.character == character &&
      other.frequency == frequency &&
      other.voiceOn == voiceOn &&
      other.speakerAllowed == speakerAllowed &&
      other.voiceId == voiceId &&
      other.volume == volume &&
      other.mutedSessionId == mutedSessionId;

  @override
  int get hashCode => Object.hash(enabled, character, frequency, voiceOn, speakerAllowed, voiceId, volume, mutedSessionId);
}

class CompanionSettingsController {
  CompanionSettingsController(this._db);
  final AppDatabase _db;

  Future<void> setEnabled(bool v) => _db.putSetting(CompanionSettings.kEnabled, '$v');
  Future<void> setCharacter(MascotConcept c) => _db.putSetting(CompanionSettings.kCharacter, c.name);
  Future<void> setFrequency(CompanionFrequency f) => _db.putSetting(CompanionSettings.kFrequency, f.name);
  Future<void> setVoiceOn(bool v) => _db.putSetting(CompanionSettings.kVoiceOn, '$v');
  Future<void> setSpeakerAllowed(bool v) => _db.putSetting(CompanionSettings.kSpeaker, '$v');
  Future<void> setVoiceId(String? id) => id == null ? _db.deleteSetting(CompanionSettings.kVoiceId) : _db.putSetting(CompanionSettings.kVoiceId, id);
  Future<void> setVolume(double v) => _db.putSetting(CompanionSettings.kVolume, v.clamp(0.1, 1.0).toStringAsFixed(2));

  /// Mute for workout [sessionId]; null unmutes.
  Future<void> setMutedSession(int? sessionId) =>
      sessionId == null ? _db.deleteSetting(CompanionSettings.kMutedSession) : _db.putSetting(CompanionSettings.kMutedSession, '$sessionId');
}
