import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Spotter does not schedule workouts on the Watch any more (the person starts a normal workout in Apple's Workout app). This only removes,
/// once, what earlier versions scheduled into the Workout app. Native: `ios/Runner/WorkoutKitBridge.swift`.
class WorkoutKitCleanup {
  static const _channel = MethodChannel('spotter/workoutkit');

  /// Removes every workout Spotter has scheduled; returns how many were removed.
  Future<int> removeAllScheduled() async {
    if (!Platform.isIOS) return 0;
    try {
      return await _channel.invokeMethod<int>('removeAll') ?? 0;
    } catch (e) {
      debugPrint('WorkoutKit cleanup failed: $e');
      return 0;
    }
  }
}
