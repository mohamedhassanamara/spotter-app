import Flutter
import WorkoutKit

/// Spotter no longer schedules anything on the Apple Watch: the person starts a normal workout in the Workout app and Spotter guides on the
/// phone. This is only the one-time cleanup of the workouts earlier versions scheduled into the Workout app (the scheduler is per app: the
/// workouts it lists are Spotter's own).
final class WorkoutKitBridge {
  private let channel: FlutterMethodChannel

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "spotter/workoutkit", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard #available(iOS 17.0, *) else { result(0); return }
      switch call.method {
      case "removeAll":
        Task { result(await Self.removeAll()) }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// Removes every workout this app has scheduled; returns how many there were.
  @available(iOS 17.0, *)
  private static func removeAll() async -> Int {
    let scheduled = await WorkoutScheduler.shared.scheduledWorkouts
    for w in scheduled { await WorkoutScheduler.shared.remove(w.plan, at: w.date) }
    return scheduled.count
  }
}
