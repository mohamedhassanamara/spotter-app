import Foundation

/// A planned cardio session as the phone sends it: warm-up, work/recovery steps with target heart-rate ranges, cool-down.
/// The same JSON shape is produced by `lib/features/cardio/data/watch_session_service.dart`.
public enum StepKind: String, Codable, Equatable {
  case warmup, work, recovery, steady, cooldown
}

public struct PlanStep: Codable, Equatable {
  public var seconds: Double
  public var kind: StepKind
  public var label: String
  /// The zone (1…5) the step is in; 0 when it has none.
  public var zone: Int
  /// Sprints and similar: judged by effort, not heart rate (no range alerts).
  public var byEffort: Bool
  public var hrLow: Double?
  public var hrHigh: Double?

  public init(seconds: Double, kind: StepKind, label: String, zone: Int = 0, byEffort: Bool = false, hrLow: Double? = nil, hrHigh: Double? = nil) {
    self.seconds = seconds
    self.kind = kind
    self.label = label
    self.zone = zone
    self.byEffort = byEffort
    self.hrLow = hrLow
    self.hrHigh = hrHigh
  }

  /// The target range, when the step has one that can alert.
  public var range: ClosedRange<Double>? {
    guard !byEffort, let lo = hrLow, let hi = hrHigh, hi > lo else { return nil }
    return lo...hi
  }
}

/// The machine, as the Watch's workout types know it.
public enum PlanActivity: String, Codable, Equatable {
  case running, cycling, elliptical, stairs, walking
}

public struct SessionPlan: Codable, Equatable {
  public var id: String
  public var title: String
  public var activity: PlanActivity
  public var indoor: Bool
  public var steps: [PlanStep]

  public init(id: String, title: String, activity: PlanActivity, indoor: Bool, steps: [PlanStep]) {
    self.id = id
    self.title = title
    self.activity = activity
    self.indoor = indoor
    self.steps = steps
  }

  public var totalSeconds: Double { steps.reduce(0) { $0 + $1.seconds } }
}
