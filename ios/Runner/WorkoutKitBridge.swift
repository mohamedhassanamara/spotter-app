import Flutter
import HealthKit
import WorkoutKit

/// WorkoutKit custom workouts: builds a session (warm-up, work/recovery steps with heart-rate alerts, cool-down) and schedules it
/// to the Apple Watch's Workout app. `support` reports, from the system itself, which activity types custom workouts support.
/// Needs iOS 17+. Scheduling needs a paired Apple Watch (not available on the simulator).
final class WorkoutKitBridge {
  private let channel: FlutterMethodChannel

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "spotter/workoutkit", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in self?.handle(call, result) }
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    guard #available(iOS 17.0, *) else { result(FlutterError(code: "unsupported", message: "WorkoutKit needs iOS 17", details: nil)); return }
    switch call.method {
    case "support": result(Self.supportTable())
    case "authorize":
      Task {
        let state = await WorkoutScheduler.shared.requestAuthorization()
        result(Self.stateName(state))
      }
    case "schedule":
      guard let args = call.arguments as? [String: Any] else { result(FlutterError(code: "args", message: "bad arguments", details: nil)); return }
      Task {
        do { result(try await Self.schedule(args)) }
        catch { result(FlutterError(code: "schedule", message: "\(error)", details: nil)) }
      }
    case "remove":
      // Removes workouts Spotter scheduled, by plan id (and day). Unknown ids are ignored.
      let ids = (call.arguments as? [String: Any])?["planIds"] as? [String] ?? []
      Task { result(await Self.remove(ids)) }
    case "scheduled":
      Task { result(await Self.scheduledIds()) }
    default: result(FlutterMethodNotImplemented)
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
    ("Walking (outdoor)", .walking, .outdoor),
    ("Walking (indoor)", .walking, .indoor),
    ("Mixed cardio", .mixedCardio, .indoor),
    ("High-intensity intervals", .highIntensityIntervalTraining, .indoor),
  ]

  /// Heart rate as WorkoutKit wants it: a frequency (beats per minute).
  @available(iOS 17.0, *)
  private static func bpm(_ v: Double) -> Measurement<UnitFrequency> { Measurement(value: v, unit: WorkoutAlertMetric.countPerMinute) }

  @available(iOS 17.0, *)
  private static func supportTable() -> [[String: Any]] {
    candidates.map { c in
      let zone = HeartRateZoneAlert(zone: 2)
      let range = HeartRateRangeAlert(target: Self.bpm(120)...Self.bpm(140))
      return [
        "name": c.name,
        "activity": c.activity.rawValue,
        "location": c.location == .indoor ? "indoor" : "outdoor",
        "customWorkout": CustomWorkout.supportsActivity(c.activity),
        "heartRateZoneAlert": CustomWorkout.supportsAlert(zone, activity: c.activity, location: c.location),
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
    case "walking": return .walking
    default: return .mixedCardio
    }
  }

  /// Arguments: name, activity, indoor, steps (warmup / blocks / cooldown), date (ms).
  /// A step: {seconds, kind: work|recovery|warmup|cooldown, hrLow?, hrHigh?, label}. A block: {reps, steps}.
  @available(iOS 17.0, *)
  /// Returns the scheduled plan's id (nil when nothing could be scheduled).
  private static func schedule(_ a: [String: Any]) async throws -> String? {
    // Without Watch authorization (or a paired Watch) nothing can be scheduled: say so instead of pretending.
    guard await WorkoutScheduler.shared.authorizationState == .authorized else { return nil }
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
    let blockDicts: [[String: Any]] = (a["blocks"] as? [[String: Any]]) ?? []
    for blockDict in blockDicts {
      let stepDicts: [[String: Any]] = (blockDict["steps"] as? [[String: Any]]) ?? []
      var steps: [IntervalStep] = []
      for sd in stepDicts {
        let purpose: IntervalStep.Purpose = (sd["kind"] as? String) == "recovery" ? .recovery : .work
        let secs = (sd["seconds"] as? Double) ?? 60
        steps.append(IntervalStep(purpose, goal: .time(secs, .seconds), alert: alert(sd)))
      }
      let reps = (blockDict["reps"] as? Int) ?? 1
      blocks.append(IntervalBlock(steps: steps, iterations: reps))
    }
    let workout = CustomWorkout(activity: act, location: location, displayName: name, warmup: warmup, blocks: blocks, cooldown: cooldown)
    let plan = WorkoutPlan(.custom(workout))
    let ms = a["date"] as? Double ?? Date().timeIntervalSince1970 * 1000
    let date = Date(timeIntervalSince1970: ms / 1000)
    let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
    await WorkoutScheduler.shared.schedule(plan, at: comps)
    return plan.id.uuidString
  }

  /// Plan ids currently scheduled in the Workout app.
  @available(iOS 17.0, *)
  private static func scheduledIds() async -> [String] {
    await WorkoutScheduler.shared.scheduledWorkouts.map { $0.plan.id.uuidString }
  }

  /// Removes the scheduled workouts whose plan id is in [ids]; returns how many were removed.
  @available(iOS 17.0, *)
  private static func remove(_ ids: [String]) async -> Int {
    guard !ids.isEmpty else { return 0 }
    var removed = 0
    for w in await WorkoutScheduler.shared.scheduledWorkouts where ids.contains(w.plan.id.uuidString) {
      await WorkoutScheduler.shared.remove(w.plan, at: w.date)
      removed += 1
    }
    return removed
  }
}
