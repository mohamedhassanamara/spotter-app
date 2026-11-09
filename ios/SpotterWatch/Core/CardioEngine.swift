import Foundation

/// One step of a cardio session as the Watch runs it, with its heart-rate range in bpm.
public struct CardioStep: Codable, Equatable {
  public var kind: String
  public var seconds: Int
  public var zone: Int
  public var label: String
  public var byEffort: Bool
  public var low: Int?
  public var high: Int?

  public var isPush: Bool { kind == "work" || ["run", "faster"].contains(label) }
  public var isEase: Bool { kind == "recovery" || ["walk", "slower"].contains(label) }
}

public enum CardioEvent: Equatable {
  /// A new step began: [push] (run / faster), [ease] (walk / slower) or neutral.
  case stepStart(index: Int, feel: StepFeel)
  /// Ten seconds before a step of 30 s or more ends.
  case headsUp(index: Int)
  case finished
  case zoneHigh, zoneLow, backInRange
}

public enum StepFeel: Equatable { case push, ease, neutral }

/// Where a session is: the plan expanded into steps, advanced by elapsed seconds (active time, so pauses do not count) plus the seconds skipped.
public struct CardioSession: Codable, Equatable {
  public let uuid: String
  public let key: String
  public let title: String
  public let modality: String
  public let variant: String
  public let startedAt: Date
  public private(set) var steps: [CardioStep]
  public private(set) var skippedSeconds: Int
  public private(set) var skippedSteps: Int
  public private(set) var levelMarks: [[Double]]
  public private(set) var level: Double?

  /// Builds the session from a variant: blocks expanded, bpm ranges from the zones (the upper part of the zone when the variant pushes harder on steady steps).
  public init(session: CardioSessionSpec, variant: VariantSpec, modality: String, zones: [ZoneSpec], uuid: String = UUID().uuidString, now: Date) {
    self.uuid = uuid
    key = session.key
    title = session.title
    self.modality = modality
    self.variant = variant.id
    startedAt = now
    skippedSeconds = 0
    skippedSteps = 0
    levelMarks = []
    level = nil
    let bias = variant.bias ?? 0
    var out: [CardioStep] = []
    for b in variant.blocks {
      for _ in 0..<max(1, b.reps) {
        for s in b.steps {
          let z = zones.first { $0.n == min(5, max(1, s.z)) }
          let effort = s.e ?? false
          var low = z?.low
          if let z, bias > 0, s.k == "steady" || s.k == "work" { low = z.low + Int((Double(z.high - z.low) * bias).rounded()) }
          out.append(CardioStep(kind: s.k, seconds: s.s, zone: s.z, label: s.l, byEffort: effort, low: effort ? nil : low, high: effort ? nil : z?.high))
        }
      }
    }
    steps = out
  }

  public var totalSeconds: Int { steps.reduce(0) { $0 + $1.seconds } }

  public struct Position: Equatable {
    public var index: Int
    public var step: CardioStep
    public var secondsIn: Int
    public var secondsLeft: Int
    public var finished: Bool
    public var next: CardioStep?
  }

  /// The position after [active] seconds of active time.
  public func position(active: Int) -> Position {
    let t = active + skippedSeconds
    var start = 0
    for (i, s) in steps.enumerated() {
      let end = start + s.seconds
      if t < end { return Position(index: i, step: s, secondsIn: t - start, secondsLeft: end - t, finished: false, next: i + 1 < steps.count ? steps[i + 1] : nil) }
      start = end
    }
    let last = steps[steps.count - 1]
    return Position(index: steps.count - 1, step: last, secondsIn: last.seconds, secondsLeft: 0, finished: true, next: nil)
  }

  /// The events between two moments of active time ([from], [to]], in order.
  public func events(from: Int, to: Int) -> [CardioEvent] {
    guard to > from else { return [] }
    var out: [CardioEvent] = []
    var start = 0
    for (i, s) in steps.enumerated() {
      let end = start + s.seconds
      let a = from + skippedSeconds, b = to + skippedSeconds
      if i > 0 && start > a && start <= b { out.append(.stepStart(index: i, feel: s.isPush ? .push : (s.isEase ? .ease : .neutral))) }
      if s.seconds >= 30, i < steps.count - 1, end - 10 > a, end - 10 <= b { out.append(.headsUp(index: i)) }
      start = end
    }
    if totalSeconds > from + skippedSeconds, totalSeconds <= to + skippedSeconds { out.append(.finished) }
    return out
  }

  /// Jumps to the start of the next step. [active] is the current active time. Returns the seconds skipped.
  @discardableResult
  public mutating func skipStep(active: Int) -> Int {
    let p = position(active: active)
    guard !p.finished else { return 0 }
    skippedSeconds += p.secondsLeft
    skippedSteps += 1
    return p.secondsLeft
  }

  /// Quick level up/down taps on a machine: the level used is recorded with the time.
  public mutating func setLevel(_ value: Double, active: Int) {
    level = value
    levelMarks.append([Double(active), value])
  }
}

/// Heart-rate alerts for the current step: out of range for 10 s → a buzz, then at most every 30 s while it stays out, and once when it is back in range.
public struct ZoneAlertEngine: Equatable {
  public var outSince: Double?
  public var lastBuzz: Double?
  public var buzzedOut = false
  public var stepIndex = -1

  public static let outSeconds = 10.0
  public static let repeatSeconds = 30.0

  public init() {}

  /// [now] is any steadily rising clock in seconds. [low]/[high]: the step's range (nil: effort-based, no alerts). [bpm]: the latest reading (nil: none).
  public mutating func evaluate(stepIndex: Int, low: Int?, high: Int?, bpm: Double?, now: Double) -> CardioEvent? {
    if stepIndex != self.stepIndex {
      self.stepIndex = stepIndex
      outSince = nil
      lastBuzz = nil
      buzzedOut = false
    }
    guard let low, let high, let bpm else { outSince = nil; return nil }
    let above = bpm > Double(high), below = bpm < Double(low)
    guard above || below else {
      outSince = nil
      if buzzedOut {
        buzzedOut = false
        lastBuzz = nil
        return .backInRange
      }
      return nil
    }
    if outSince == nil { outSince = now }
    let outFor = now - (outSince ?? now)
    let due = outFor >= Self.outSeconds && (lastBuzz == nil || now - lastBuzz! >= Self.repeatSeconds)
    guard due else { return nil }
    lastBuzz = now
    buzzedOut = true
    return above ? .zoneHigh : .zoneLow
  }
}

/// Time in each zone and the average, for the summary on the Watch.
public struct CardioStats {
  public static func timeInZonePct(samples: [(sec: Int, bpm: Double)], position: (Int) -> CardioStep?) -> Double? {
    var inRange = 0, total = 0
    for s in samples {
      guard let st = position(s.sec), let lo = st.low, let hi = st.high else { continue }
      total += 1
      if s.bpm >= Double(lo) && s.bpm <= Double(hi) { inRange += 1 }
    }
    return total == 0 ? nil : Double(inRange) / Double(total) * 100
  }
}
