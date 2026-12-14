import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/companion.dart';

/// Where a line goes.
enum VoiceRoute {
  /// Spoken in the ear (music ducks under it).
  headphones,

  /// Spoken through the phone speaker (only when allowed; the silent switch mutes it).
  speaker,

  /// Not spoken: the text bubble and a haptic instead.
  silent,
}

/// Headphones only by default: no headphones and no permission to use the speaker means the bubble, not the voice.
VoiceRoute routeFor({required bool voiceOn, required bool headphones, required bool speakerAllowed}) {
  if (!voiceOn) return VoiceRoute.silent;
  if (headphones) return VoiceRoute.headphones;
  return speakerAllowed ? VoiceRoute.speaker : VoiceRoute.silent;
}

class VoiceInfo {
  const VoiceInfo({required this.id, required this.name, required this.language, required this.quality});
  final String id, name, language;

  /// 0 default, 1 enhanced, 2 premium.
  final int quality;

  String get qualityLabel => const ['', 'Enhanced', 'Premium'][quality.clamp(0, 2)];
}

/// The phone's own text-to-speech (iOS AVSpeechSynthesizer through `spotter/speech`).
abstract class VoiceService {
  Future<bool> headphonesConnected();
  Future<List<VoiceInfo>> voices();
  Future<String?> bestVoiceId();

  /// Speaks [text]; completes when the voice is done (or at once when it can't speak).
  Future<void> speak(String text, {required CompanionTone tone, required VoiceRoute route, String? voiceId, double volume = 1});
  Future<void> stop();

  /// True while speaking; drives the mascot's mouth.
  ValueListenable<bool> get speaking;
}

class ChannelVoiceService implements VoiceService {
  ChannelVoiceService() {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'start':
          _speaking.value = true;
        case 'done':
          _speaking.value = false;
          final c = _done;
          _done = null;
          if (c != null && !c.isCompleted) c.complete();
      }
    });
  }

  static const _channel = MethodChannel('spotter/speech');
  final _speaking = ValueNotifier(false);
  Completer<void>? _done;

  @override
  ValueListenable<bool> get speaking => _speaking;

  @override
  Future<bool> headphonesConnected() async {
    try {
      return await _channel.invokeMethod<bool>('headphones') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<List<VoiceInfo>> voices() async {
    try {
      final raw = await _channel.invokeListMethod<Map<Object?, Object?>>('voices') ?? const [];
      final list = [
        for (final m in raw)
          VoiceInfo(id: '${m['id']}', name: '${m['name']}', language: '${m['language']}', quality: (m['quality'] as int?) ?? 0),
      ]..sort((a, b) => b.quality != a.quality ? b.quality.compareTo(a.quality) : a.name.compareTo(b.name));
      return list;
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  @override
  Future<String?> bestVoiceId() async {
    try {
      return await _channel.invokeMethod<String>('bestVoice');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> speak(String text, {required CompanionTone tone, required VoiceRoute route, String? voiceId, double volume = 1}) async {
    if (route == VoiceRoute.silent) return;
    final v = voiceFor(tone);
    final done = Completer<void>();
    final previous = _done;
    _done = done;
    if (previous != null && !previous.isCompleted) previous.complete();
    try {
      await _channel.invokeMethod<bool>('speak', {
        'text': text,
        'voice': voiceId,
        'rate': v.rate,
        'pitch': v.pitch,
        'volume': volume,
        'route': route == VoiceRoute.headphones ? 'headphones' : 'speaker',
      });
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
    // Never wait forever on a lost callback.
    await done.future.timeout(Duration(milliseconds: 1500 + text.length * 90), onTimeout: () => _speaking.value = false);
  }

  @override
  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } on MissingPluginException {
      // No native side (host tests).
    } on PlatformException {
      // Nothing to stop.
    }
    _speaking.value = false;
  }
}

/// Tests and host builds: no audio, records what would have been said.
class FakeVoiceService implements VoiceService {
  FakeVoiceService({this.headphones = false});
  bool headphones;
  final spoken = <(String, VoiceRoute)>[];
  final _speaking = ValueNotifier(false);

  @override
  ValueListenable<bool> get speaking => _speaking;
  @override
  Future<bool> headphonesConnected() async => headphones;
  @override
  Future<List<VoiceInfo>> voices() async => const [VoiceInfo(id: 'test', name: 'Test', language: 'en-US', quality: 1)];
  @override
  Future<String?> bestVoiceId() async => 'test';
  @override
  Future<void> speak(String text, {required CompanionTone tone, required VoiceRoute route, String? voiceId, double volume = 1}) async {
    if (route != VoiceRoute.silent) spoken.add((text, route));
  }

  @override
  Future<void> stop() async {}
}
