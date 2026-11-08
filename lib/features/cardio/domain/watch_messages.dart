import 'modality.dart';
import 'plan_models.dart';
import 'zones.dart';

/// The messages between the phone and the Spotter Watch app: plain maps (they travel through the mirrored workout session and
/// WatchConnectivity as JSON). The Swift side is `ios/SpotterWatch/Core/WireMessages.swift` and `PlanModel.swift`: keep both in step.
enum WatchPhase {
  running,
  paused,
  ended,
  saved,
  discarded;

  static WatchPhase? fromName(String? n) {
    for (final p in values) {
      if (p.name == n) return p;
    }
    return null;
  }

  /// The session is over on the Watch.
  bool get isOver => this == ended || this == saved || this == discarded;
}

/// Watch → phone, about once a second while a session runs, and on every change of phase or step.
class WatchState {
  const WatchState({required this.sid, required this.phase, required this.elapsed, required this.stepIndex, this.hr, this.hrAtMs, this.avgHr, required this.sentAtMs, this.seq = 0});

  final String sid;
  final WatchPhase phase;

  /// Active seconds (pauses excluded).
  final double elapsed;
  final int stepIndex;
  final double? hr;

  /// The Watch's clock when the reading was taken (ms since 1970).
  final double? hrAtMs;
  final double? avgHr;

  /// The Watch's clock when this was sent (ms since 1970).
  final double sentAtMs;
  final int seq;

  static WatchState? fromMap(Map<Object?, Object?> m) {
    final phase = WatchPhase.fromName(m['phase'] as String?);
    final sid = m['sid'];
    final elapsed = m['elapsed'];
    final sentAt = m['sentAtMs'];
    if (phase == null || sid is! String || elapsed is! num || sentAt is! num) return null;
    return WatchState(
      sid: sid,
      phase: phase,
      elapsed: elapsed.toDouble(),
      stepIndex: (m['stepIndex'] as num?)?.toInt() ?? 0,
      hr: (m['hr'] as num?)?.toDouble(),
      hrAtMs: (m['hrAtMs'] as num?)?.toDouble(),
      avgHr: (m['avgHr'] as num?)?.toDouble(),
      sentAtMs: sentAt.toDouble(),
      seq: (m['seq'] as num?)?.toInt() ?? 0,
    );
  }

  /// How old the heart-rate reading is, as of [now] (the clocks of the two devices are the system's, both set by the network).
  Duration? hrAge(DateTime now) {
    final at = hrAtMs;
    if (at == null || hr == null) return null;
    final ms = now.millisecondsSinceEpoch - at;
    return Duration(milliseconds: ms < 0 ? 0 : ms.round());
  }

  /// How long this message took to arrive.
  Duration latency(DateTime now) {
    final ms = now.millisecondsSinceEpoch - sentAtMs;
    return Duration(milliseconds: ms < 0 ? 0 : ms.round());
  }
}

/// Phone → Watch commands.
enum WatchCommand {
  pause,
  resume,

  /// End and save to Health.
  end,

  /// End without saving.
  discard,

  /// Send the full state now (after a reconnect, or when the phone app was reopened).
  snapshot,

  /// Start mirroring to the phone again.
  mirror,
}

/// The plan as the Watch app wants it (`SessionPlan` in Swift): the flat list of steps with target heart-rate ranges.
Map<String, Object?> watchPlanPayload({required String sid, required PlannedSession session, required HrZones zones}) {
  String kind(StepKind k) => k.name;
  return {
    'id': sid,
    'title': session.title ?? session.type.label,
    'activity': switch (session.modality) {
      CardioModality.outdoorRun || CardioModality.treadmill => 'running',
      CardioModality.bike => 'cycling',
      CardioModality.elliptical => 'elliptical',
      CardioModality.stairMachine => 'stairs',
    },
    'indoor': session.modality != CardioModality.outdoorRun,
    'steps': [
      for (final s in session.steps)
        {
          'seconds': s.seconds.toDouble(),
          'kind': kind(s.kind),
          'label': s.label,
          'zone': s.zone,
          'byEffort': s.byEffort,
          if (!s.byEffort && s.zone >= 1) 'hrLow': zones.zone(s.zone).low.toDouble(),
          if (!s.byEffort && s.zone >= 1) 'hrHigh': zones.zone(s.zone).high.toDouble(),
        },
    ],
  };
}
