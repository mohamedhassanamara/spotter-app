import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What the phone knows about the paired Watch.
class WatchStatus {
  const WatchStatus({this.supported = false, this.paired = false, this.appInstalled = false, this.reachable = false, this.activated = false});
  final bool supported;
  final bool paired;
  final bool appInstalled;
  final bool reachable;
  final bool activated;

  factory WatchStatus.fromMap(Map<Object?, Object?> m) => WatchStatus(
        supported: m['supported'] == true,
        paired: m['paired'] == true,
        appInstalled: m['appInstalled'] == true,
        reachable: m['reachable'] == true,
        activated: m['activated'] == true,
      );

  @override
  bool operator ==(Object other) =>
      other is WatchStatus && other.supported == supported && other.paired == paired && other.appInstalled == appInstalled && other.reachable == reachable && other.activated == activated;
  @override
  int get hashCode => Object.hash(supported, paired, appInstalled, reachable, activated);
}

/// The phone's end of the Watch connection (WatchConnectivity and the mirrored workout session). Native: `ios/Runner/WatchBridge.swift`.
/// An interface so tests can stand in a fake Watch.
abstract interface class WatchLink {
  Future<WatchStatus> status();

  /// Hands the snapshot to WatchConnectivity (application context, or a file when it is large). Returns how it went ("context" | "file" | "unavailable").
  Future<String> pushSnapshot(String json, int seq);

  /// Payloads from the Watch that arrived while the app was not running (finished workouts), as JSON strings with their ids.
  Future<List<({String id, String json})>> drainInbox();
  Future<void> ack(List<String> ids);

  /// Events: `{type: status, ...}`, `{type: inbox}`, `{type: live, state: {...}}`, `{type: mirror, connected: bool}`.
  Stream<Map<Object?, Object?>> get events;
}

class ChannelWatchLink implements WatchLink {
  static const _channel = MethodChannel('spotter/watch');
  static const _events = EventChannel('spotter/watch/events');

  @override
  Future<WatchStatus> status() async {
    if (!Platform.isIOS) return const WatchStatus();
    try {
      return WatchStatus.fromMap(await _channel.invokeMapMethod<Object?, Object?>('status') ?? const {});
    } catch (e) {
      debugPrint('Watch status failed: $e');
      return const WatchStatus();
    }
  }

  @override
  Future<String> pushSnapshot(String json, int seq) async {
    if (!Platform.isIOS) return 'unavailable';
    try {
      return await _channel.invokeMethod<String>('pushSnapshot', {'json': json, 'seq': seq}) ?? 'unavailable';
    } catch (e) {
      debugPrint('Watch push failed: $e');
      return 'unavailable';
    }
  }

  @override
  Future<List<({String id, String json})>> drainInbox() async {
    if (!Platform.isIOS) return const [];
    try {
      final rows = await _channel.invokeListMethod<Map<Object?, Object?>>('drainInbox') ?? const [];
      return [for (final r in rows) (id: r['id']! as String, json: r['json']! as String)];
    } catch (e) {
      debugPrint('Watch inbox failed: $e');
      return const [];
    }
  }

  @override
  Future<void> ack(List<String> ids) async {
    if (!Platform.isIOS || ids.isEmpty) return;
    try {
      await _channel.invokeMethod<void>('ack', {'ids': ids});
    } catch (_) {}
  }

  // One platform stream for everyone: the native side supports a single active listener on the channel, so every consumer shares this one.
  late final Stream<Map<Object?, Object?>> _shared = _events.receiveBroadcastStream().where((e) => e is Map).cast<Map<Object?, Object?>>().asBroadcastStream();

  @override
  Stream<Map<Object?, Object?>> get events => Platform.isIOS ? _shared : const Stream.empty();
}

/// A Watch for tests: records what was pushed, holds an inbox, and lets the test emit events.
class FakeWatchLink implements WatchLink {
  WatchStatus current = const WatchStatus(supported: true, paired: true, appInstalled: true, reachable: true, activated: true);
  final pushed = <({String json, int seq})>[];
  final inbox = <({String id, String json})>[];
  final acked = <String>[];
  final _controller = StreamController<Map<Object?, Object?>>.broadcast();

  void emit(Map<Object?, Object?> e) => _controller.add(e);

  @override
  Future<WatchStatus> status() async => current;

  @override
  Future<String> pushSnapshot(String json, int seq) async {
    pushed.add((json: json, seq: seq));
    return 'context';
  }

  @override
  Future<List<({String id, String json})>> drainInbox() async => [...inbox];

  @override
  Future<void> ack(List<String> ids) async {
    acked.addAll(ids);
    inbox.removeWhere((r) => ids.contains(r.id));
  }

  @override
  Stream<Map<Object?, Object?>> get events => _controller.stream;
}
