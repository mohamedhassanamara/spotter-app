import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/haptics.dart';
import '../../../core/providers.dart';
import '../data/companion_settings.dart';
import '../data/voice.dart';
import '../domain/companion.dart';
import '../domain/director.dart';
import '../domain/message_library.dart';
import '../rig/mascot_pose.dart';

final companionSettingsProvider = StreamProvider<CompanionSettings>(
  (ref) => ref.watch(databaseProvider).watchSettings().map(CompanionSettings.fromMap).distinct(),
);

final currentCompanionSettingsProvider =
    Provider<CompanionSettings>((ref) => ref.watch(companionSettingsProvider).value ?? const CompanionSettings());

final companionSettingsControllerProvider = Provider((ref) => CompanionSettingsController(ref.watch(databaseProvider)));

/// The phone's voice; tests override it with [FakeVoiceService].
final voiceServiceProvider = Provider<VoiceService>((ref) => ChannelVoiceService());

final messageLibraryProvider = FutureProvider<MessageLibrary>(
  (ref) async => MessageLibrary.parse(await rootBundle.loadString('assets/companion/messages.json')),
);

/// What Spotter shows right now.
class SpotterState {
  const SpotterState({this.ambient = MascotState.idle, this.reaction, this.line, this.talking = false, this.lastLine, this.seq = 0});

  /// The background pose from the screen (watching a set, resting).
  final MascotState ambient;

  /// A short reaction pose that wins over [ambient] while a line plays.
  final MascotState? reaction;

  /// The line on screen (null: no bubble).
  final CompanionLine? line;

  /// Mouth moving (the voice is speaking, or the bubble is being "said").
  final bool talking;

  /// The last line said (tap the mascot to hear it again).
  final CompanionLine? lastLine;

  /// Bumps with every new line (the bubble animates in again even for the same text).
  final int seq;

  MascotState get pose => reaction ?? ambient;

  SpotterState copyWith({MascotState? ambient, MascotState? reaction, bool clearReaction = false, CompanionLine? line, bool clearLine = false, bool? talking, CompanionLine? lastLine, int? seq}) =>
      SpotterState(
        ambient: ambient ?? this.ambient,
        reaction: clearReaction ? null : reaction ?? this.reaction,
        line: clearLine ? null : line ?? this.line,
        talking: talking ?? this.talking,
        lastLine: lastLine ?? this.lastLine,
        seq: seq ?? this.seq,
      );
}

/// Spotter's single voice: every screen asks it to [say] something; it applies the settings (on/off, mute, frequency),
/// picks the tone and the line, shows one bubble at a time and speaks through headphones (or the speaker when allowed).
class CompanionController extends Notifier<SpotterState> {
  final director = CompanionDirector();
  final _random = math.Random();
  Timer? _hide;
  Timer? _mouth;
  int? _workout;

  @override
  SpotterState build() {
    final voice = ref.watch(voiceServiceProvider);
    void onSpeaking() {
      if (state.line != null || !voice.speaking.value) state = state.copyWith(talking: voice.speaking.value);
    }

    voice.speaking.addListener(onSpeaking);
    ref.onDispose(() {
      voice.speaking.removeListener(onSpeaking);
      _hide?.cancel();
      _mouth?.cancel();
    });
    return const SpotterState();
  }

  CompanionSettings get _settings => ref.read(currentCompanionSettingsProvider);

  /// The workout Spotter is in: a new id resets "no repeats" and the per-set budget.
  void enterWorkout(int sessionId) {
    if (_workout == sessionId) return;
    _workout = sessionId;
    director.resetWorkout();
  }

  void setAmbient(MascotState s) {
    if (state.ambient != s) state = state.copyWith(ambient: s);
  }

  /// How long a line stays on screen: long enough to read, never long enough to annoy.
  static Duration showFor(String text) => Duration(milliseconds: (1800 + text.length * 55).clamp(2600, 6500));

  /// Says [e] if the settings and the frequency allow it. Returns the line said, if any.
  Future<CompanionLine?> say(
    CompanionEvent e, {
    Map<String, String> values = const {},
    CompanionSituation situation = const CompanionSituation(),
    String? slot,
  }) async {
    final s = _settings;
    if (!s.enabled) return null;
    if (e.inWorkout && s.mutedFor(_workout)) return null;
    // Loads once (the first line of a session may wait a few milliseconds for it).
    final MessageLibrary library;
    try {
      library = ref.read(messageLibraryProvider).value ?? await ref.read(messageLibraryProvider.future);
    } catch (_) {
      return null;
    }
    final now = ref.read(clockProvider)();
    director.frequency = s.frequency;
    if (!director.allows(e, now, slot: slot)) return null;
    final tone = toneFor(e, situation);
    final line = library.pick(e, tone, values: {'unit': 'kg', ...values}, used: director.used, random: _random);
    if (line == null) {
      // Out of fresh lines: still react, silently.
      if (e.level == Chattiness.key) _react(stateFor(e, tone), const Duration(seconds: 2));
      return null;
    }
    final shown = showFor(line.text);
    director.record(e, line.id, now, shown, slot: slot);
    _show(line, stateFor(e, tone), shown);
    await _voice(line);
    return line;
  }

  /// Says a line chosen by the screen (Home's line of the day): shown and spoken, no frequency check.
  Future<void> sayLine(CompanionLine line) async {
    if (!_settings.enabled) return;
    _show(line, stateFor(line.event, line.tone), showFor(line.text));
    await _voice(line);
  }

  /// Tap on the mascot: the last line again (no frequency check, it was asked for).
  Future<void> repeatLast() async {
    final line = state.lastLine;
    if (line == null || !_settings.enabled) return;
    _show(line, stateFor(line.event, line.tone), showFor(line.text));
    await _voice(line);
  }

  /// Long-press: quiet for the rest of this workout (persisted, so a restart keeps it).
  Future<void> muteWorkout() async {
    final id = _workout;
    if (id == null) return;
    await ref.read(companionSettingsControllerProvider).setMutedSession(id);
    await ref.read(voiceServiceProvider).stop();
    dismiss();
  }

  void dismiss() {
    _hide?.cancel();
    director.clear();
    state = state.copyWith(clearLine: true, clearReaction: true, talking: false);
  }

  void _react(MascotState pose, Duration d) {
    _hide?.cancel();
    state = state.copyWith(reaction: pose);
    _hide = Timer(d, () => state = state.copyWith(clearReaction: true));
  }

  void _show(CompanionLine line, MascotState pose, Duration d) {
    _hide?.cancel();
    state = state.copyWith(line: line, reaction: pose, talking: true, lastLine: line, seq: state.seq + 1);
    _hide = Timer(d, () => state = state.copyWith(clearLine: true, clearReaction: true, talking: false));
  }

  Future<void> _voice(CompanionLine line) async {
    final s = _settings;
    final voice = ref.read(voiceServiceProvider);
    final route = routeFor(voiceOn: s.voiceOn, headphones: await voice.headphonesConnected(), speakerAllowed: s.speakerAllowed);
    if (route == VoiceRoute.silent) {
      // Read, not heard: a light tap says "look".
      Haptics.select();
      // The mouth moves for about as long as the line would take to say.
      _mouth?.cancel();
      _mouth = Timer(Duration(milliseconds: (line.text.length * 45).clamp(600, 2600)), () {
        if (state.line?.id == line.id) state = state.copyWith(talking: false);
      });
      return;
    }
    await voice.speak(line.text, tone: line.tone, route: route, voiceId: s.voiceId, volume: s.volume);
  }
}

final companionProvider = NotifierProvider<CompanionController, SpotterState>(CompanionController.new);
