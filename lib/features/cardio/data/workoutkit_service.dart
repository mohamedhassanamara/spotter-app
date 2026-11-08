import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/modality.dart';
import '../domain/plan_models.dart';
import '../domain/zones.dart';

/// One row of the WorkoutKit support table, as reported by the system itself.
class WorkoutKitSupportRow {
  const WorkoutKitSupportRow({required this.name, required this.location, required this.customWorkout, required this.heartRateZoneAlert, required this.heartRateRangeAlert});
  final String name;
  final String location;
  final bool customWorkout;
  final bool heartRateZoneAlert;
  final bool heartRateRangeAlert;
}

/// Builds Apple's WorkoutKit custom workouts (warm-up, work/recovery steps with heart-rate range alerts, cool-down) and
/// schedules them to the Watch's Workout app. Native: `ios/Runner/WorkoutKitBridge.swift`.
class WorkoutKitService {
  static const _channel = MethodChannel('spotter/workoutkit');

  Future<List<WorkoutKitSupportRow>> support() async {
    if (!Platform.isIOS) return const [];
    try {
      final rows = await _channel.invokeListMethod<Map<Object?, Object?>>('support') ?? const [];
      return [
        for (final r in rows)
          WorkoutKitSupportRow(
            name: r['name']! as String,
            location: r['location']! as String,
            customWorkout: r['customWorkout'] == true,
            heartRateZoneAlert: r['heartRateZoneAlert'] == true,
            heartRateRangeAlert: r['heartRateRangeAlert'] == true,
          ),
      ];
    } catch (e) {
      debugPrint('WorkoutKit support failed: $e');
      return const [];
    }
  }

  Future<String> authorize() async {
    if (!Platform.isIOS) return 'unavailable';
    try {
      return await _channel.invokeMethod<String>('authorize') ?? 'unknown';
    } catch (e) {
      return 'error: $e';
    }
  }

  /// Activity type for a machine (the closest supported type; see the support table).
  static String activityFor(CardioModality m) => switch (m) {
        CardioModality.outdoorRun || CardioModality.treadmill => 'running',
        CardioModality.bike => 'cycling',
        CardioModality.elliptical => 'elliptical',
        CardioModality.stairMachine => 'stairs',
      };

  /// The channel payload for [s]: heart-rate range alerts on steps with a target zone (not on sprints, which go by effort).
  static Map<String, Object?> payload(PlannedSession s, HrZones zones, DateTime when) {
    Map<String, Object?> step(SessionStep x) => {
          'seconds': x.seconds.toDouble(),
          'kind': x.kind == StepKind.recovery ? 'recovery' : 'work',
          'label': x.label,
          if (!x.byEffort && x.zone >= 1) 'hrLow': zones.zone(x.zone).low.toDouble(),
          if (!x.byEffort && x.zone >= 1) 'hrHigh': zones.zone(x.zone).high.toDouble(),
        };
    final first = s.blocks.first, last = s.blocks.last;
    final mid = s.blocks.length > 2 ? s.blocks.sublist(1, s.blocks.length - 1) : <StepBlock>[];
    return {
      'name': s.title ?? s.type.label,
      'activity': activityFor(s.modality),
      'indoor': s.modality != CardioModality.outdoorRun,
      'warmup': step(first.steps.first),
      'cooldown': step(last.steps.first),
      'blocks': [
        for (final b in mid) {'reps': b.reps, 'steps': [for (final x in b.steps) step(x)]},
      ],
      'date': when.millisecondsSinceEpoch.toDouble(),
    };
  }

  /// Schedules [s] and returns the scheduled plan's id (null when nothing was scheduled: no Watch, not authorized, an error).
  Future<String?> schedule(PlannedSession s, HrZones zones, DateTime when) async {
    if (!Platform.isIOS) return null;
    try {
      return await _channel.invokeMethod<String>('schedule', payload(s, zones, when));
    } catch (e) {
      debugPrint('WorkoutKit schedule failed: $e');
      return null;
    }
  }

  /// Removes scheduled workouts by plan id; returns how many were removed.
  Future<int> remove(List<String> planIds) async {
    if (!Platform.isIOS || planIds.isEmpty) return 0;
    try {
      return await _channel.invokeMethod<int>('remove', {'planIds': planIds}) ?? 0;
    } catch (e) {
      debugPrint('WorkoutKit remove failed: $e');
      return 0;
    }
  }

  /// Plan ids currently scheduled in the Workout app.
  Future<List<String>> scheduled() async {
    if (!Platform.isIOS) return const [];
    try {
      return await _channel.invokeListMethod<String>('scheduled') ?? const [];
    } catch (_) {
      return const [];
    }
  }
}
