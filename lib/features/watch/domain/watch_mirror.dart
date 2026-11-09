import 'dart:convert';

import 'watch_schema.dart';

/// What the phone shows of a workout running on the Watch (read only). The Watch sends the full state each time, so a missed message
/// never leaves a gap: the next one repairs it.
class MirrorSet {
  const MirrorSet({required this.exercise, required this.warmup, required this.weight, required this.reps, this.effort});
  final int exercise;
  final bool warmup;
  final double weight;
  final int reps;
  final int? effort;
}

class MirrorRest {
  const MirrorRest({required this.endsAt, required this.total});
  final DateTime endsAt;
  final int total;
}

class MirrorStep {
  const MirrorStep({required this.name, required this.left, required this.total, required this.zone, this.low, this.high, this.next, this.index = 0, this.count = 0});
  final String name;
  final int left, total, zone, index, count;
  final int? low, high;
  final String? next;
}

class MirrorState {
  const MirrorState({
    required this.uuid,
    required this.kind,
    required this.seq,
    required this.phase,
    required this.title,
    required this.startedAt,
    required this.elapsed,
    this.hr,
    this.exerciseIndex = 0,
    this.exerciseCount = 0,
    this.exerciseName = '',
    this.setNumber = 0,
    this.setsTotal = 0,
    this.rest,
    this.sets = const [],
    required this.receivedAt,
    this.step,
    this.total = 0,
  });
  final String uuid;

  /// Cardio: the current step (name, seconds left, bpm range, zone) and the session's total seconds.
  final MirrorStep? step;
  final int total;

  /// strength | cardio
  final String kind;
  final int seq;

  /// running | paused | ended | saved | discarded
  final String phase;
  final String title;
  final DateTime startedAt;
  final int elapsed;
  final double? hr;
  final int exerciseIndex;
  final int exerciseCount;
  final String exerciseName;
  final int setNumber;
  final int setsTotal;
  final MirrorRest? rest;
  final List<MirrorSet> sets;
  final DateTime receivedAt;

  bool get live => phase == 'running' || phase == 'paused';
  bool get over => phase == 'ended' || phase == 'saved' || phase == 'discarded';

  static MirrorState? parse(Map<Object?, Object?> j, DateTime now) {
    try {
      if (((j['schema'] as num?)?.toInt() ?? 0) > kWatchSchema) return null;
      final uuid = j['uuid'];
      if (uuid is! String) return null;
      final ex = j['exercise'] is Map ? j['exercise'] as Map : const {};
      final rest = j['rest'] is Map ? j['rest'] as Map : null;
      return MirrorState(
        uuid: uuid,
        kind: j['kind'] as String? ?? 'strength',
        seq: (j['seq'] as num?)?.toInt() ?? 0,
        phase: j['phase'] as String? ?? 'running',
        title: j['title'] as String? ?? 'Workout',
        startedAt: DateTime.fromMillisecondsSinceEpoch(((j['startedAt'] as num?) ?? now.millisecondsSinceEpoch).toInt()),
        elapsed: (j['elapsed'] as num?)?.toInt() ?? 0,
        hr: (j['hr'] as num?)?.toDouble(),
        exerciseIndex: (ex['index'] as num?)?.toInt() ?? 0,
        exerciseCount: (ex['count'] as num?)?.toInt() ?? 0,
        exerciseName: ex['name'] as String? ?? '',
        setNumber: (ex['set'] as num?)?.toInt() ?? 0,
        setsTotal: (ex['of'] as num?)?.toInt() ?? 0,
        rest: rest == null || rest['endsAt'] is! num ? null : MirrorRest(endsAt: DateTime.fromMillisecondsSinceEpoch((rest['endsAt'] as num).toInt()), total: (rest['total'] as num?)?.toInt() ?? 0),
        sets: [
          for (final s in (j['sets'] as List? ?? const []))
            if (s is Map && s['w'] is num && s['r'] is num)
              MirrorSet(exercise: (s['ex'] as num?)?.toInt() ?? 0, warmup: s['warmup'] == true, weight: (s['w'] as num).toDouble(), reps: (s['r'] as num).toInt(), effort: (s['effort'] as num?)?.toInt()),
        ],
        receivedAt: now,
        total: (j['total'] as num?)?.toInt() ?? 0,
        step: j['cardio'] is Map ? _step(j['cardio'] as Map<Object?, Object?>) : null,
      );
    } catch (_) {
      return null;
    }
  }

  static MirrorStep _step(Map<Object?, Object?> c) => MirrorStep(
        name: c['name'] as String? ?? '',
        left: (c['left'] as num?)?.toInt() ?? 0,
        total: (c['total'] as num?)?.toInt() ?? 0,
        zone: (c['zone'] as num?)?.toInt() ?? 1,
        low: (c['low'] as num?)?.toInt(),
        high: (c['high'] as num?)?.toInt(),
        next: c['next'] as String?,
        index: (c['index'] as num?)?.toInt() ?? 0,
        count: (c['count'] as num?)?.toInt() ?? 0,
      );

  static MirrorState? parseJson(String json, DateTime now) {
    try {
      final j = jsonDecode(json);
      return j is Map ? parse(j, now) : null;
    } catch (_) {
      return null;
    }
  }
}

/// The phone's view of the Watch workout: the latest state, whether the mirror link is up, and how stale the data is.
class MirrorView {
  const MirrorView({this.state, this.connected = false});
  final MirrorState? state;
  final bool connected;

  bool get active => state != null && state!.live;

  /// A workout is on the Watch and the link dropped, or nothing arrived for a while: the phone says "reconnecting", the Watch keeps recording.
  bool staleAt(DateTime now, {Duration after = const Duration(seconds: 20)}) => active && now.difference(state!.receivedAt) > after;
}

/// The mirrored-view state machine, as a pure function.
///  - a state of a new workout (another uuid) replaces the old one;
///  - an older state of the same workout (lower seq) is ignored: delivery can reorder;
///  - an over state (ended / saved / discarded) is kept so the screen can say it is over, and is cleared by [clear];
///  - losing the link does not clear a live workout: the Watch is still recording.
MirrorView reduceMirror(MirrorView cur, {MirrorState? state, bool? connected, bool clear = false}) {
  if (clear) return MirrorView(connected: connected ?? cur.connected);
  var s = cur.state;
  if (state != null) {
    if (s == null || s.uuid != state.uuid || state.seq >= s.seq) s = state;
  }
  return MirrorView(state: s, connected: connected ?? cur.connected);
}
