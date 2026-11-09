import 'dart:convert';

/// The wire format between the iPhone and the Watch app. Documented in docs/WATCH_SCHEMA.md; the Swift side is `ios/SpotterWatch/Core/Wire.swift`.
/// Every payload carries `schema`. A reader accepts [kWatchSchema] and older versions (migrating), and ignores what it does not know.
const int kWatchSchema = 2;

/// A set the Watch logged. [effort] is reps in reserve: 0 = to failure, 1, 2, 3 (3 means "3 or more"); null = not rated.
class WatchSet {
  const WatchSet({required this.warmup, required this.weight, required this.reps, this.effort, this.drop = false, required this.at});
  final bool warmup;
  final double weight;
  final int reps;
  final int? effort;
  final bool drop;
  final DateTime at;

  /// The phone stores effort as RPE: failure is 10, 1 left is 9, 2 left is 8, 3+ left is 7.
  double? get rpe => effort == null ? null : (10 - effort!).toDouble();

  static WatchSet? fromJson(Object? j) {
    if (j is! Map) return null;
    final w = j['w'], r = j['r'], at = j['at'];
    if (w is! num || r is! num || at is! num) return null;
    return WatchSet(
      warmup: j['warmup'] == true,
      weight: w.toDouble(),
      reps: r.toInt(),
      effort: (j['effort'] as num?)?.toInt(),
      drop: j['drop'] == true,
      at: DateTime.fromMillisecondsSinceEpoch(at.toInt()),
    );
  }
}

class WatchExerciseResult {
  const WatchExerciseResult({required this.exerciseId, required this.name, this.routineExerciseId, this.superset, this.suggestedWeight, this.suggestedReps, this.repMin = 6, this.repMax = 10, this.rest = 120, this.rir = 2, required this.sets});
  final String exerciseId;
  final String name;
  final int? routineExerciseId;
  final int? superset;

  /// What the phone suggested (the first working set of the snapshot), for override detection.
  final double? suggestedWeight;
  final int? suggestedReps;
  final int repMin;
  final int repMax;
  final int rest;
  final int rir;
  final List<WatchSet> sets;
}

/// A finished strength workout from the Watch. [uuid] makes the merge idempotent. [hkWorkoutUuid] links it to the HKWorkout the Watch saved.
class WatchStrengthResult {
  const WatchStrengthResult({
    required this.uuid,
    required this.routineName,
    this.routineId,
    required this.startedAt,
    required this.endedAt,
    this.hkWorkoutUuid,
    this.avgHr,
    this.maxHr,
    this.activeKcal,
    required this.exercises,
  });
  final String uuid;
  final String routineName;
  final int? routineId;
  final DateTime startedAt;
  final DateTime endedAt;
  final String? hkWorkoutUuid;
  final double? avgHr;
  final double? maxHr;
  final double? activeKcal;
  final List<WatchExerciseResult> exercises;

  int get completedSets => exercises.fold(0, (a, e) => a + e.sets.where((s) => !s.warmup).length);

  /// Null when the payload is not a usable strength result (wrong kind, a newer schema this build cannot read, missing fields).
  static WatchStrengthResult? parse(String json) {
    try {
      final j = jsonDecode(json);
      if (j is! Map || j['kind'] != 'strength') return null;
      if (((j['schema'] as num?)?.toInt() ?? 0) > kWatchSchema) return null;
      final uuid = j['uuid'], start = j['startedAt'], end = j['endedAt'];
      if (uuid is! String || start is! num || end is! num) return null;
      final exs = <WatchExerciseResult>[];
      for (final e in (j['exercises'] as List? ?? const [])) {
        if (e is! Map || e['exerciseId'] is! String) continue;
        final sets = [for (final s in (e['sets'] as List? ?? const [])) ?WatchSet.fromJson(s)];
        if (sets.isEmpty) continue;
        exs.add(WatchExerciseResult(
          exerciseId: e['exerciseId'] as String,
          name: e['name'] as String? ?? e['exerciseId'] as String,
          routineExerciseId: (e['routineExerciseId'] as num?)?.toInt(),
          superset: (e['superset'] as num?)?.toInt(),
          suggestedWeight: (e['sw'] as num?)?.toDouble(),
          suggestedReps: (e['sr'] as num?)?.toInt(),
          repMin: (e['repMin'] as num?)?.toInt() ?? 6,
          repMax: (e['repMax'] as num?)?.toInt() ?? 10,
          rest: (e['rest'] as num?)?.toInt() ?? 120,
          rir: (e['rir'] as num?)?.toInt() ?? 2,
          sets: sets,
        ));
      }
      return WatchStrengthResult(
        uuid: uuid,
        routineName: j['routineName'] as String? ?? 'Workout',
        routineId: (j['routineId'] as num?)?.toInt(),
        startedAt: DateTime.fromMillisecondsSinceEpoch(start.toInt()),
        endedAt: DateTime.fromMillisecondsSinceEpoch(end.toInt()),
        hkWorkoutUuid: j['hkWorkoutUuid'] as String?,
        avgHr: (j['avgHr'] as num?)?.toDouble(),
        maxHr: (j['maxHr'] as num?)?.toDouble(),
        activeKcal: (j['activeKcal'] as num?)?.toDouble(),
        exercises: exs,
      );
    } catch (_) {
      return null;
    }
  }

  /// A payload the Watch sent for a workout it discarded: the phone drops the record (if it had one) and keeps nothing.
  static String? discardedUuid(String json) {
    try {
      final j = jsonDecode(json);
      if (j is Map && j['kind'] == 'strength' && j['discarded'] == true && j['uuid'] is String) return j['uuid'] as String;
    } catch (_) {}
    return null;
  }
}


/// A finished cardio session from the Watch (schema 2): what the phone needs to run its own results and adaptation pipeline without polling Health.
class WatchCardioResult {
  const WatchCardioResult({
    required this.uuid,
    required this.key,
    required this.modality,
    required this.variant,
    required this.startedAt,
    required this.endedAt,
    required this.elapsedSeconds,
    this.hkWorkoutUuid,
    this.rating,
    this.hr = const [],
    this.levelMarks = const [],
    this.skippedSteps = 0,
  });
  final String uuid;

  /// The planned session's key ("w3-d2").
  final String key;
  final String modality;

  /// planned | optimized | push
  final String variant;
  final DateTime startedAt, endedAt;
  final int elapsedSeconds;
  final String? hkWorkoutUuid;

  /// easy | justRight | hard | couldntFinish, as the Watch's emoji rating.
  final String? rating;

  /// Heart-rate samples (time, bpm), thinned to one every 5 s.
  final List<({DateTime at, double bpm})> hr;
  final List<({int atSec, double level})> levelMarks;
  final int skippedSteps;

  static WatchCardioResult? parse(String json) {
    try {
      final j = jsonDecode(json);
      if (j is! Map || j['kind'] != 'cardio' || j['discarded'] == true) return null;
      if (((j['schema'] as num?)?.toInt() ?? 0) > kWatchSchema) return null;
      final uuid = j['uuid'], key = j['key'], start = j['startedAt'], end = j['endedAt'];
      if (uuid is! String || key is! String || start is! num || end is! num) return null;
      return WatchCardioResult(
        uuid: uuid,
        key: key,
        modality: j['modality'] as String? ?? 'treadmill',
        variant: j['variant'] as String? ?? 'planned',
        startedAt: DateTime.fromMillisecondsSinceEpoch(start.toInt()),
        endedAt: DateTime.fromMillisecondsSinceEpoch(end.toInt()),
        elapsedSeconds: (j['elapsed'] as num?)?.toInt() ?? ((end - start) / 1000).round(),
        hkWorkoutUuid: j['hkWorkoutUuid'] as String?,
        rating: j['rating'] as String?,
        hr: [
          for (final p in (j['hr'] as List? ?? const []))
            if (p is List && p.length >= 2 && p[0] is num && p[1] is num) (at: DateTime.fromMillisecondsSinceEpoch((p[0] as num).toInt()), bpm: (p[1] as num).toDouble()),
        ],
        levelMarks: [
          for (final m in (j['levels'] as List? ?? const []))
            if (m is List && m.length >= 2 && m[0] is num && m[1] is num) (atSec: (m[0] as num).toInt(), level: (m[1] as num).toDouble()),
        ],
        skippedSteps: (j['skippedSteps'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }

  /// "kind: cardioSkip": the person skipped a session on the Watch.
  static String? skippedKey(String json) {
    try {
      final j = jsonDecode(json);
      if (j is Map && j['kind'] == 'cardioSkip' && j['key'] is String) return j['key'] as String;
    } catch (_) {}
    return null;
  }

  /// The Watch discarded a cardio workout.
  static String? discardedUuid(String json) {
    try {
      final j = jsonDecode(json);
      if (j is Map && j['kind'] == 'cardio' && j['discarded'] == true && j['uuid'] is String) return j['uuid'] as String;
    } catch (_) {}
    return null;
  }
}
