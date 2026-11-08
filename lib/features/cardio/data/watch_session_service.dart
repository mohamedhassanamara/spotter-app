import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/watch_messages.dart';

/// What the phone knows about the Watch (WatchConnectivity).
class WatchStatus {
  const WatchStatus({this.supported = false, this.paired = false, this.appInstalled = false, this.reachable = false, this.mirrored = false});
  final bool supported;
  final bool paired;

  /// The Spotter Watch app is installed (otherwise the WorkoutKit fallback is used).
  final bool appInstalled;
  final bool reachable;

  /// A mirrored workout session from the Watch is attached.
  final bool mirrored;

  static const none = WatchStatus();
}

sealed class WatchEvent {
  const WatchEvent();
}

/// The Watch's state: through the mirrored workout session (`mirror`) or WatchConnectivity (`wc`).
class WatchStateEvent extends WatchEvent {
  const WatchStateEvent(this.state, this.via);
  final WatchState state;
  final String via;
}

class WatchReachabilityEvent extends WatchEvent {
  const WatchReachabilityEvent(this.reachable);
  final bool reachable;
}

class WatchMirrorEvent extends WatchEvent {
  const WatchMirrorEvent(this.connected);
  final bool connected;
}

/// The phone's side of the Spotter Watch app. Native: `ios/Runner/WatchBridge.swift`.
abstract interface class WatchSessionService {
  Future<WatchStatus> status();

  /// Health permissions the mirrored session needs on the phone.
  Future<bool> authorize();

  /// Sends the plan and launches the Watch app, which starts the workout session by itself. False when the launch failed
  /// (Watch locked, not reachable, app not installed).
  Future<bool> start(Map<String, Object?> plan);
  Future<void> send(WatchCommand command);
  Stream<WatchEvent> get events;
}

class ChannelWatchSessionService implements WatchSessionService {
  static const _channel = MethodChannel('spotter/watch');
  static const _events = EventChannel('spotter/watch/events');

  Stream<WatchEvent>? _stream;

  @override
  Future<WatchStatus> status() async {
    if (!Platform.isIOS) return WatchStatus.none;
    try {
      final m = await _channel.invokeMapMethod<Object?, Object?>('status') ?? const {};
      return WatchStatus(
        supported: m['supported'] == true,
        paired: m['paired'] == true,
        appInstalled: m['appInstalled'] == true,
        reachable: m['reachable'] == true,
        mirrored: m['mirrored'] == true,
      );
    } catch (e) {
      debugPrint('Watch status failed: $e');
      return WatchStatus.none;
    }
  }

  @override
  Future<bool> authorize() async {
    if (!Platform.isIOS) return false;
    try {
      return await _channel.invokeMethod<bool>('authorize') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> start(Map<String, Object?> plan) async {
    if (!Platform.isIOS) return false;
    try {
      final r = await _channel.invokeMapMethod<Object?, Object?>('start', {'plan': plan});
      return r?['started'] == true;
    } catch (e) {
      debugPrint('Watch start failed: $e');
      return false;
    }
  }

  @override
  Future<void> send(WatchCommand command) async {
    if (!Platform.isIOS) return;
    try {
      await _channel.invokeMethod<bool>('send', {'cmd': command.name});
    } catch (e) {
      debugPrint('Watch command ${command.name} failed: $e');
    }
  }

  @override
  Stream<WatchEvent> get events => _stream ??= !Platform.isIOS
      ? const Stream<WatchEvent>.empty()
      : _events.receiveBroadcastStream().map<WatchEvent?>((raw) {
          if (raw is! Map) return null;
          switch (raw['type']) {
            case 'state':
              final s = raw['state'];
              final state = s is Map ? WatchState.fromMap(s) : null;
              return state == null ? null : WatchStateEvent(state, '${raw['via']}');
            case 'reachability':
              return WatchReachabilityEvent(raw['reachable'] == true);
            case 'mirror':
              return WatchMirrorEvent(raw['connected'] == true);
          }
          return null;
        }).where((e) => e != null).cast<WatchEvent>().asBroadcastStream();
}

/// Tests: scripted status and events, and a record of what the phone sent.
class FakeWatchSessionService implements WatchSessionService {
  FakeWatchSessionService({this.statusValue = const WatchStatus(), this.startResult = true});
  WatchStatus statusValue;
  bool startResult;
  final sent = <WatchCommand>[];
  final starts = <Map<String, Object?>>[];
  final _controller = StreamController<WatchEvent>.broadcast();

  void emit(WatchEvent e) => _controller.add(e);

  @override
  Future<WatchStatus> status() async => statusValue;
  @override
  Future<bool> authorize() async => true;
  @override
  Future<bool> start(Map<String, Object?> plan) async {
    starts.add(plan);
    return startResult;
  }

  @override
  Future<void> send(WatchCommand command) async => sent.add(command);
  @override
  Stream<WatchEvent> get events => _controller.stream;
}
