import Flutter
import HealthKit
import WorkoutKit

/// WorkoutKit custom workouts: builds a session (warm-up, work/recovery steps with heart-rate range alerts, cool-down) and schedules it
/// to the Apple Watch's Workout app, where the person starts it. Spotter never starts or controls the workout. Needs iOS 17+; scheduling needs a
/// paired Apple Watch. The scheduler is per app: the workouts it lists are Spotter's own.
final class WorkoutKitBridge {
  private let channel: FlutterMethodChannel

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "spotter/workoutkit", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in self?.handle(call, result) }
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    guard #available(iOS 17.0, *) else {
      switch call.method {
      case "authorize", "authorizationState": result("unsupported")
      case "schedule": result(["status": "unsupported"])
      case "scheduled": result([String]())
      default: result(0)
      }
      return
    }
    switch call.method {
    case "support": result(Self.supportTable())
    case "authorize":
      Task { result(Self.stateName(await WorkoutScheduler.shared.requestAuthorization())) }
    case "authorizationState":
      Task { result(Self.stateName(await WorkoutScheduler.shared.authorizationState)) }
    case "schedule":
      guard let args = call.arguments as? [String: Any] else { result(FlutterError(code: "args", message: "bad arguments", details: nil)); return }
      Task { result(await Self.schedule(args)) }
    case "scheduled":
      Task { result(await WorkoutScheduler.shared.scheduledWorkouts.map { $0.plan.id.uuidString }) }
    case "remove":
      let ids = (call.arguments as? [String: Any])?["ids"] as? [String] ?? []
      Task { result(await Self.remove(ids)) }
    case "removeAll":
      Task { result(await Self.remove(nil)) }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: support table

  @available(iOS 17.0, *)
  private static let candidates: [(name: String, activity: HKWorkoutActivityType, location: HKWorkoutSessionLocationType)] = [
    ("Outdoor run", .running, .outdoor),
    ("Treadmill (indoor run)", .running, .indoor),
    ("Indoor bike", .cycling, .indoor),
    ("Stair machine (stair climbing)", .stairClimbing, .indoor),
    ("Stairs (stair stepper)", .stairs, .indoor),
    ("Elliptical", .elliptical, .indoor),
  ]

  /// Heart rate as WorkoutKit wants it: a frequency (beats per minute).
  @available(iOS 17.0, *)
  private static func bpm(_ v: Double) -> Measurement<UnitFrequency> { Measurement(value: v, unit: WorkoutAlertMetric.countPerMinute) }

  @available(iOS 17.0, *)
  private static func supportTable() -> [[String: Any]] {
    candidates.map { c in
      let range = HeartRateRangeAlert(target: bpm(120)...bpm(140))
      return [
        "name": c.name,
        "activity": c.activity.rawValue,
        "location": c.location == .indoor ? "indoor" : "outdoor",
        "customWorkout": CustomWorkout.supportsActivity(c.activity),
        "heartRateRangeAlert": CustomWorkout.supportsAlert(range, activity: c.activity, location: c.location),
      ]
    }
  }

  @available(iOS 17.0, *)
  private static func stateName(_ s: WorkoutScheduler.AuthorizationState) -> String {
    switch s {
    case .authorized: return "authorized"
    case .denied: return "denied"
    case .restricted: return "restricted"
    case .notDetermined: return "notDetermined"
    @unknown default: return "unknown"
    }
  }

  // MARK: scheduling

  @available(iOS 17.0, *)
  private static func activity(_ name: String) -> HKWorkoutActivityType {
    switch name {
    case "running": return .running
    case "cycling": return .cycling
    case "elliptical": return .elliptical
    case "stairs": return .stairClimbing
    default: return .mixedCardio
    }
  }

  /// Arguments: name, activity, indoor, warmup, blocks, cooldown, date (ms). A step: {seconds, kind, hrLow?, hrHigh?, label}.
  /// Returns {status: ok|denied|restricted|notDetermined|error, id?, message?}.
  @available(iOS 17.0, *)
  private static func schedule(_ a: [String: Any]) async -> [String: Any] {
    var state = await WorkoutScheduler.shared.authorizationState
    if state == .notDetermined { state = await WorkoutScheduler.shared.requestAuthorization() }
    guard state == .authorized else { return ["status": stateName(state)] }
    let name = a["name"] as? String ?? "Spotter cardio"
    let act = activity(a["activity"] as? String ?? "")
    let location: HKWorkoutSessionLocationType = (a["indoor"] as? Bool ?? true) ? .indoor : .outdoor

    func alert(_ s: [String: Any]) -> (any WorkoutAlert)? {
      guard let lo = s["hrLow"] as? Double, let hi = s["hrHigh"] as? Double, hi > lo else { return nil }
      let r = HeartRateRangeAlert(target: bpm(lo)...bpm(hi))
      return CustomWorkout.supportsAlert(r, activity: act, location: location) ? r : nil
    }
    func step(_ s: [String: Any]) -> WorkoutStep {
      let goal = WorkoutGoal.time((s["seconds"] as? Double) ?? 60, .seconds)
      if #available(iOS 18.0, *) { return WorkoutStep(goal: goal, alert: alert(s), displayName: s["label"] as? String) }
      return WorkoutStep(goal: goal, alert: alert(s))
    }

    var warmup: WorkoutStep?
    var cooldown: WorkoutStep?
    if let w = a["warmup"] as? [String: Any] { warmup = step(w) }
    if let c = a["cooldown"] as? [String: Any] { cooldown = step(c) }
    var blocks: [IntervalBlock] = []
    for blockDict in (a["blocks"] as? [[String: Any]]) ?? [] {
      var steps: [IntervalStep] = []
      for sd in (blockDict["steps"] as? [[String: Any]]) ?? [] {
        let purpose: IntervalStep.Purpose = (sd["kind"] as? String) == "recovery" ? .recovery : .work
        steps.append(IntervalStep(purpose, goal: .time((sd["seconds"] as? Double) ?? 60, .seconds), alert: alert(sd)))
      }
      blocks.append(IntervalBlock(steps: steps, iterations: (blockDict["reps"] as? Int) ?? 1))
    }
    let workout = CustomWorkout(activity: act, location: location, displayName: name, warmup: warmup, blocks: blocks, cooldown: cooldown)
    guard CustomWorkout.supportsActivity(act) else { return ["status": "error", "message": "This activity is not supported for custom workouts."] }
    let plan = WorkoutPlan(.custom(workout))
    let ms = a["date"] as? Double ?? Date().timeIntervalSince1970 * 1000
    let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: Date(timeIntervalSince1970: ms / 1000))
    await WorkoutScheduler.shared.schedule(plan, at: comps)
    return ["status": "ok", "id": plan.id.uuidString]
  }

  /// Removes the scheduled workouts whose plan id is in [ids] (all of them when nil); returns how many were removed. Unknown ids are ignored.
  @available(iOS 17.0, *)
  private static func remove(_ ids: [String]?) async -> Int {
    var removed = 0
    for w in await WorkoutScheduler.shared.scheduledWorkouts where ids == nil || ids!.contains(w.plan.id.uuidString) {
      await WorkoutScheduler.shared.remove(w.plan, at: w.date)
      removed += 1
    }
    return removed
  }
}
