import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// The app's three sounds, made for it (tool/sound/make_sounds.py). They play over music, follow the silent switch, and can be turned
/// off in Settings. The third one, `ready`, is the sound of the "rest is over" notification.
abstract final class Sounds {
  static const _channel = MethodChannel('spotter/sound');
  static final bool _host = Platform.environment.containsKey('FLUTTER_TEST');

  /// Settings → Look → Sounds.
  static bool on = true;

  /// A set is logged: a plate slides home.
  static void plate() => _play('plate');

  /// The workout is done, a rank is reached: the bar comes down and rings.
  static void done() => _play('done');

  static void _play(String name) {
    if (!on || _host || !Platform.isIOS) return;
    unawaited(_channel.invokeMethod<void>('play', name).catchError((Object _) {}));
  }
}
