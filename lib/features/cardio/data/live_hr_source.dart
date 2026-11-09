import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/live_hr.dart';

/// The live heart rate from Apple Health: the samples the Watch's Workout app writes while a workout runs. Native:
/// `ios/Runner/HeartRateStreamBridge.swift` (an anchored query with an update handler, plus background delivery).
abstract interface class LiveHrSource {
  /// Every sample written to Health from [from] on, as it arrives (the first batch holds what is there already).
  Stream<HrReading> readings();
  Future<void> start(DateTime from);
  Future<void> stop();
}

class ChannelLiveHrSource implements LiveHrSource {
  static const _channel = MethodChannel('spotter/cardio_hr');
  static const _events = EventChannel('spotter/cardio_hr/events');

  Stream<HrReading>? _stream;

  @override
  Stream<HrReading> readings() => _stream ??= !Platform.isIOS
      ? const Stream<HrReading>.empty()
      : _events.receiveBroadcastStream().expand<HrReading>((raw) {
          if (raw is! Map) return const [];
          final arrived = DateTime.fromMillisecondsSinceEpoch(((raw['arrivedMs'] as num?) ?? DateTime.now().millisecondsSinceEpoch).round());
          return [
            for (final s in (raw['samples'] as List<Object?>? ?? const []).cast<List<Object?>>())
              HrReading(at: DateTime.fromMillisecondsSinceEpoch((s[0]! as num).round()), arrivedAt: arrived, bpm: (s[1]! as num).toDouble()),
          ];
        }).asBroadcastStream();

  @override
  Future<void> start(DateTime from) async {
    if (!Platform.isIOS) return;
    try {
      await _channel.invokeMethod<bool>('start', {'from': from.millisecondsSinceEpoch.toDouble()});
    } catch (e) {
      debugPrint('Live heart rate start failed: $e');
    }
  }

  @override
  Future<void> stop() async {
    if (!Platform.isIOS) return;
    try {
      await _channel.invokeMethod<bool>('stop');
    } catch (e) {
      debugPrint('Live heart rate stop failed: $e');
    }
  }
}

/// Tests and screenshots: readings pushed by hand.
class FakeLiveHrSource implements LiveHrSource {
  final _controller = StreamController<HrReading>.broadcast();
  DateTime? startedFrom;
  var stops = 0;

  void push(HrReading r) => _controller.add(r);

  @override
  Stream<HrReading> readings() => _controller.stream;
  @override
  Future<void> start(DateTime from) async => startedFrom = from;
  @override
  Future<void> stop() async => stops++;
}
