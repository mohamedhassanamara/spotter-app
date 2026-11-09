import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../domain/live_hr.dart';
import '../domain/max_hr.dart';
import 'live_hr_source.dart';

final liveHrSourceProvider = Provider<LiveHrSource>((ref) => ChannelLiveHrSource());

/// What the session screen shows of the heart rate, re-evaluated every second so the age ticks and a reading goes stale on time.
class LiveHrState {
  const LiveHrState({this.latest, this.age, this.stale = true, this.bpm, this.count = 0, this.delay, this.noWorkoutHint = false, this.lastDelay});

  final HrReading? latest;

  /// How old the newest sample is ("HR · 4 s ago"); null without any.
  final Duration? age;

  /// Over ~20 s old (or none): greyed out, the guidance goes by feel and the timer.
  final bool stale;

  /// The number to coach with: null when stale.
  final double? bpm;
  final int count;
  final HrDelayStats? delay;

  /// The delay of the newest sample (the debug overlay).
  final Duration? lastDelay;

  /// No sample after the first minute: "Start a workout on your Watch to see live heart rate."
  final bool noWorkoutHint;
}

/// Follows the live heart rate for one session. The samples come from Apple Health ([LiveHrSource]); this keeps them de-duplicated
/// ([LiveHrTracker]), measures the real Health-sync delay (logged per session: min / median / max), and hands the data to the results.
class LiveHeartRate extends Notifier<LiveHrState> {
  var _tracker = LiveHrTracker();
  Timer? _timer;
  StreamSubscription<HrReading>? _sub;
  DateTime? _start;

  static const delayLogKey = 'hr_delay_log';

  @override
  LiveHrState build() {
    ref.onDispose(() {
      _timer?.cancel();
      _sub?.cancel();
    });
    return const LiveHrState();
  }

  DateTime _now() => ref.read(clockProvider)();

  /// The samples seen live this session (for the results, merged with Health's).
  List<HrSample> get samples => _tracker.toSamples();
  List<HrReading> get readings => _tracker.readings;

  Future<void> start(DateTime from) async {
    _timer?.cancel();
    await _sub?.cancel();
    _tracker = LiveHrTracker();
    _start = from;
    state = const LiveHrState();
    final src = ref.read(liveHrSourceProvider);
    _sub = src.readings().listen((r) {
      if (_tracker.add(r)) _refresh();
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _refresh());
    await src.start(from);
  }

  void _refresh() {
    final now = _now();
    final latest = _tracker.latest;
    state = LiveHrState(
      latest: latest,
      age: _tracker.age(now),
      stale: _tracker.isStale(now),
      bpm: _tracker.currentBpm(now),
      count: _tracker.count,
      delay: _tracker.delayStats(),
      lastDelay: latest?.delay,
      noWorkoutHint: _start != null && _tracker.showNoWorkoutHint(_start!, now),
    );
  }

  /// The session is over: stops the stream and logs the Health-sync delay of this session. Returns the stats (null without samples).
  Future<HrDelayStats?> stop() async {
    _timer?.cancel();
    await _sub?.cancel();
    _sub = null;
    await ref.read(liveHrSourceProvider).stop();
    final stats = _tracker.delayStats();
    if (stats != null) {
      debugPrint('$stats');
      try {
        final db = ref.read(databaseProvider);
        final raw = await db.getSetting(delayLogKey);
        final log = raw == null ? <Object?>[] : (jsonDecode(raw) as List<Object?>);
        log.add({'at': _now().toIso8601String(), ...stats.toJson()});
        await db.putSetting(delayLogKey, jsonEncode(log.length > 30 ? log.sublist(log.length - 30) : log));
      } catch (_) {
        // The log is a debugging aid: never in the way.
      }
    }
    return stats;
  }
}

final liveHeartRateProvider = NotifierProvider<LiveHeartRate, LiveHrState>(LiveHeartRate.new);

