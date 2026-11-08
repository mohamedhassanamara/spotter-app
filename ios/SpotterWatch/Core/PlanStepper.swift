import Foundation

/// Where a session is at a given amount of active time.
public struct StepPosition: Equatable {
  public var index: Int
  public var step: PlanStep
  public var secondsIn: Double
  public var secondsLeft: Double
  public var totalLeft: Double
  public var next: PlanStep?
  public var finished: Bool
}

public enum PlanStepper {
  /// The step at [elapsed] seconds of active time (pauses excluded). Past the end it stays on the last step, `finished`.
  public static func position(_ plan: SessionPlan, elapsed: Double) -> StepPosition? {
    guard !plan.steps.isEmpty else { return nil }
    let e = max(0, elapsed)
    var t = 0.0
    for (i, s) in plan.steps.enumerated() {
      let end = t + s.seconds
      if e < end {
        return StepPosition(index: i, step: s, secondsIn: e - t, secondsLeft: end - e, totalLeft: plan.totalSeconds - e,
                            next: i + 1 < plan.steps.count ? plan.steps[i + 1] : nil, finished: false)
      }
      t = end
    }
    let last = plan.steps[plan.steps.count - 1]
    return StepPosition(index: plan.steps.count - 1, step: last, secondsIn: last.seconds, secondsLeft: 0, totalLeft: 0, next: nil, finished: true)
  }

  /// The step indexes entered in the half-open interval (from, to] of active time: for a haptic at every step change.
  public static func stepStarts(_ plan: SessionPlan, from: Double, to: Double) -> [Int] {
    var out: [Int] = []
    var t = 0.0
    for (i, s) in plan.steps.enumerated() {
      if i > 0 && t > from && t <= to { out.append(i) }
      t += s.seconds
    }
    return out
  }
}
