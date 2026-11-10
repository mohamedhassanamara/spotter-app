import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What came of scheduling a workout.
class ScheduleResult {
  const ScheduleResult(this.status, {this.id, this.message});

  /// ok | denied | restricted | notDetermined | unsupported | error
  final String status;
  final String? id;
  final String? message;
  bool get ok => status == 'ok' && id != null;
}

/// Schedules custom workouts to the Watch's Workout app with WorkoutKit and removes them again. Native: `ios/Runner/WorkoutKitBridge.swift`.
/// (The scheduler is per app: what it lists is Spotter's own.)
abstract interface class WorkoutKitService {
  Future<ScheduleResult> schedule(Map<String, Object?> payload);
  Future<int> remove(List<String> ids);

  /// Plan ids currently scheduled; null when WorkoutKit cannot be asked.
  Future<List<String>?> scheduledIds();
  Future<String> authorizationState();

  /// Shows the system's permission sheet when the state is undetermined; returns the state after. (The sheet never comes back once it was answered.)
  Future<String> requestAuthorization();
}

class ChannelWorkoutKitService implements WorkoutKitService {
  static const _channel = MethodChannel('spotter/workoutkit');

  @override
  Future<ScheduleResult> schedule(Map<String, Object?> payload) async {
    if (!Platform.isIOS) return const ScheduleResult('unsupported');
    try {
      final r = await _channel.invokeMapMethod<String, Object?>('schedule', payload) ?? const {};
      return ScheduleResult(r['status'] as String? ?? 'error', id: r['id'] as String?, message: r['message'] as String?);
    } catch (e) {
      debugPrint('WorkoutKit schedule failed: $e');
      return ScheduleResult('error', message: '$e');
    }
  }

  @override
  Future<int> remove(List<String> ids) async {
    if (!Platform.isIOS || ids.isEmpty) return 0;
    try {
      return await _channel.invokeMethod<int>('remove', {'ids': ids}) ?? 0;
    } catch (e) {
      debugPrint('WorkoutKit remove failed: $e');
      return 0;
    }
  }

  @override
  Future<List<String>?> scheduledIds() async {
    if (!Platform.isIOS) return null;
    try {
      return (await _channel.invokeListMethod<String>('scheduled'))?.toList();
    } catch (e) {
      debugPrint('WorkoutKit list failed: $e');
      return null;
    }
  }

  @override
  Future<String> requestAuthorization() async {
    if (!Platform.isIOS) return 'unsupported';
    try {
      return await _channel.invokeMethod<String>('authorize') ?? 'unknown';
    } catch (_) {
      return 'unknown';
    }
  }

  @override
  Future<String> authorizationState() async {
    if (!Platform.isIOS) return 'unsupported';
    try {
      return await _channel.invokeMethod<String>('authorizationState') ?? 'unknown';
    } catch (_) {
      return 'unknown';
    }
  }
}

/// Overridden in tests with a fake.
final workoutKitServiceProvider = Provider<WorkoutKitService>((ref) => ChannelWorkoutKitService());

/// Stands in for WorkoutKit in tests: a list of scheduled plan ids.
class FakeWorkoutKitService implements WorkoutKitService {
  final scheduled = <String>[];
  final removedLog = <String>[];
  var _next = 0;
  /// Schedule outcome ('ok' | 'error' | …) and the authorization state ('authorized' | 'notDetermined' | 'denied' | 'restricted' | 'unsupported').
  String status = 'ok';
  String auth = 'authorized';
  var requested = 0;
  bool grantOnRequest = true;

  @override
  Future<ScheduleResult> schedule(Map<String, Object?> payload) async {
    if (auth != 'authorized') return ScheduleResult(auth);
    if (status != 'ok') return ScheduleResult(status, message: 'The Watch did not take it');
    final id = 'plan-${_next++}';
    scheduled.add(id);
    return ScheduleResult('ok', id: id);
  }

  @override
  Future<int> remove(List<String> ids) async {
    var n = 0;
    for (final id in ids) {
      if (scheduled.remove(id)) {
        removedLog.add(id);
        n++;
      }
    }
    return n;
  }

  @override
  Future<List<String>?> scheduledIds() async => [...scheduled];

  @override
  Future<String> authorizationState() async => auth;

  @override
  Future<String> requestAuthorization() async {
    requested++;
    if (auth == 'notDetermined') auth = grantOnRequest ? 'authorized' : 'denied';
    return auth;
  }
}
