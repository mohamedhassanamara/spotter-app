import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether there is a Watch to talk to.
class WatchStatus {
  const WatchStatus({this.supported = false, this.paired = false, this.installed = false, this.reachable = false});
  final bool supported, paired, installed, reachable;

  factory WatchStatus.fromMap(Map<Object?, Object?> m) =>
      WatchStatus(supported: m['supported'] == true, paired: m['paired'] == true, installed: m['installed'] == true, reachable: m['reachable'] == true);

  @override
  bool operator ==(Object other) =>
      other is WatchStatus && other.supported == supported && other.paired == paired && other.installed == installed && other.reachable == reachable;
  @override
  int get hashCode => Object.hash(supported, paired, installed, reachable);
}

/// The native end of the Watch link (ios/Runner/WatchBridge.swift; android/app/…/WearBridge.kt for Wear OS).
abstract interface class WatchChannel {
  /// {type: status, …} · {type: inbox} · {type: beat, …}
  Stream<Map<String, Object?>> get events;
  Future<WatchStatus> status();

  /// Sends the state: [live] at once when the Watch is listening, and with [plan] (null: unchanged) for the next time it is.
  Future<void> push(String live, String? plan);

  /// The commands that arrived and have not been acknowledged, oldest first, as JSON.
  Future<List<String>> inbox();
  Future<void> ack(List<String> ids);

  /// Opens the Watch app in workout mode: for lifting, or for the cardio [activity] (running, cycling, elliptical, stairs).
  Future<bool> launch({String? activity, bool indoor = true});

  /// Saves what a Wear OS watch recorded to Health Connect, which the watch cannot do itself: {start, end, title, kcal, beats: [[at, bpm]],
  /// parts: [{from, to, reps}]}. False when it could not (an Apple Watch saves its own).
  Future<bool> save(Map<String, Object?> workout);
}

class NativeWatchChannel implements WatchChannel {
  const NativeWatchChannel();
  static const _channel = MethodChannel('spotter/watch');
  static const _events = EventChannel('spotter/watch/events');
  static bool get _on => !kIsWeb && (Platform.isIOS || Platform.isAndroid);

  Future<T?> _call<T>(String method, [Object? args]) async {
    if (!_on) return null;
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      debugPrint('Watch: $method failed: ${e.message}');
      return null;
    }
  }

  @override
  Stream<Map<String, Object?>> get events =>
      _on ? _events.receiveBroadcastStream().where((e) => e is Map).map((e) => (e as Map).cast<String, Object?>()) : const Stream.empty();

  @override
  Future<WatchStatus> status() async => WatchStatus.fromMap(await _call<Map<Object?, Object?>>('status') ?? const {});

  @override
  Future<void> push(String live, String? plan) => _call<void>('push', {'live': live, 'plan': ?plan});

  @override
  Future<List<String>> inbox() async => (await _call<List<Object?>>('inbox') ?? const []).whereType<String>().toList();

  @override
  Future<void> ack(List<String> ids) => _call<void>('ack', {'ids': ids});

  @override
  Future<bool> launch({String? activity, bool indoor = true}) async => await _call<bool>('launch', {'activity': ?activity, 'indoor': indoor}) ?? false;

  @override
  Future<bool> save(Map<String, Object?> workout) async => await _call<bool>('save', workout) ?? false;
}

final watchChannelProvider = Provider<WatchChannel>((ref) => const NativeWatchChannel());

/// Android: whether what a watch recorded may be written to Health Connect; with [ask], after asking. True where nothing has to be asked.
Future<bool> watchSaveAccess({required bool ask}) async {
  if (kIsWeb || !Platform.isAndroid) return true;
  try {
    return await const MethodChannel('spotter/cardio_health').invokeMethod<bool>(ask ? 'requestSaveWatch' : 'canSaveWatch') ?? true;
  } on PlatformException {
    return true; // No Health Connect on this phone.
  }
}
