import Foundation

public enum ZoneEvent: Equatable {
  /// Above the target range for a while (and again every `repeatEvery` seconds while it lasts).
  case tooHigh
  /// Below the target range for a while.
  case tooLow
  /// Back inside after an alert.
  case backInRange
}

/// When the Watch buzzes about heart rate. Quiet by design: a reading must stay out of the range for `holdSeconds` before the first
/// alert, alerts repeat no faster than `repeatEvery`, nothing fires during the `graceSeconds` after a step change (the heart rate is
/// catching up), and "back in range" only follows an alert and only after `settleSeconds` inside. Steps judged by effort never alert.
public struct ZoneAlertEngine {
  public var holdSeconds: Double = 10
  public var repeatEvery: Double = 30
  public var graceSeconds: Double = 15
  public var settleSeconds: Double = 3

  public init() {}

  private var stepIndex: Int?
  private var stepStartedAt: Double = 0
  private var outsideSince: Double?
  private var insideSince: Double?
  private var lastAlertAt: Double?
  private var alerted = false

  /// Call with every reading. [now] is any monotonic clock in seconds. Returns the event to signal, if any.
  public mutating func evaluate(stepIndex index: Int, step: PlanStep, bpm: Double?, now: Double) -> ZoneEvent? {
    if stepIndex != index {
      stepIndex = index
      stepStartedAt = now
      outsideSince = nil
      insideSince = nil
      lastAlertAt = nil
      alerted = false
    }
    guard let range = step.range, let bpm else { return nil }
    if now - stepStartedAt < graceSeconds { return nil }
    if bpm > range.upperBound || bpm < range.lowerBound {
      insideSince = nil
      let since = outsideSince ?? now
      outsideSince = since
      guard now - since >= holdSeconds else { return nil }
      if let last = lastAlertAt, now - last < repeatEvery { return nil }
      lastAlertAt = now
      alerted = true
      return bpm > range.upperBound ? .tooHigh : .tooLow
    }
    outsideSince = nil
    let since = insideSince ?? now
    insideSince = since
    if alerted && now - since >= settleSeconds {
      alerted = false
      lastAlertAt = nil
      return .backInRange
    }
    return nil
  }
}
