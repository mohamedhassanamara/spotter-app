import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Spoken cues, countdown beeps and the screen-awake switch of a session. Native: `ios/Runner/CueAudioBridge.swift`.
abstract interface class CueAudio {
  Future<void> speak(String text);

  /// A countdown beep (a lower one for the last second).
  Future<void> beep({bool last = false});
  Future<void> keepAwake(bool on);
  Future<void> stop();
}

class ChannelCueAudio implements CueAudio {
  static const _channel = MethodChannel('spotter/cue_audio');

  Future<void> _call(String m, [Object? args]) async {
    if (!Platform.isIOS) return;
    try {
      await _channel.invokeMethod<Object?>(m, args);
    } catch (e) {
      debugPrint('Cue audio $m failed: $e');
    }
  }

  @override
  Future<void> speak(String text) => _call('speak', {'text': text});
  @override
  Future<void> beep({bool last = false}) => _call('beep', {'final': last});
  @override
  Future<void> keepAwake(bool on) => _call('keepAwake', {'on': on});
  @override
  Future<void> stop() => _call('stop');
}

/// Tests: records what would have been said, beeped and switched.
class FakeCueAudio implements CueAudio {
  final spoken = <String>[];
  var beeps = 0;
  var lastBeeps = 0;
  bool? awake;

  @override
  Future<void> speak(String text) async => spoken.add(text);
  @override
  Future<void> beep({bool last = false}) async => last ? lastBeeps++ : beeps++;
  @override
  Future<void> keepAwake(bool on) async => awake = on;
  @override
  Future<void> stop() async {}
}
