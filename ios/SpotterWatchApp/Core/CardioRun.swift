import Foundation

// A cardio session, the same as lib/features/cardio/domain/cardio_run.dart: where it stands follows from the clock, the pauses and the skips, so
// the iPhone and the Watch show the same second without talking to each other.

public struct RunStep: Codable, Equatable, Sendable {
  /// warmup, steady, work, recovery, cooldown
  public var k: String
  public var s: Int
  public var z: Int
  public var n: String
  /// The heart-rate range; nil when the step goes by effort.
  public var lo: Int?
  public var hi: Int?
  public init(k: String, s: Int, z: Int, n: String, lo: Int? = nil, hi: Int? = nil) { self.k = k; self.s = s; self.z = z; self.n = n; self.lo = lo; self.hi = hi }

  /// Only the work is judged for being too low: nobody has to be in the zone while warming up.
  public var isWork: Bool { k == "work" || k == "steady" }

  public func pace(_ bpm: Double?) -> RunPace {
    guard let bpm, bpm > 0, let lo, let hi else { return .none }
    if bpm > Double(hi) { return .high }
    return bpm < Double(lo) && isWork ? .low : .right
  }
}

/// How the heart rate stands to the step's range.
public enum RunPace: Sendable { case none, low, right, high }

public struct RunPosition: Equatable, Sendable {
  public var index: Int
  public var step: RunStep
  public var secondsIn: Int
  public var secondsLeft: Int
  public var next: RunStep?
  /// Every step is done, this many seconds ago.
  public var over: Int?
  public var isOver: Bool { over != nil }
}

public struct CardioRun: Codable, Equatable, Sendable {
  public var id: String
  public var key: String?
  public var title: String
  /// running, cycling, elliptical, stairs: the workout type in Health.
  public var activity: String
  public var indoor: Bool
  public var steps: [RunStep]
  public var startedAt: Double
  public var pausedAt: Double?
  public var pausedMs: Int
  /// Seconds of the plan that were skipped.
  public var skipped: Int
  public var option: String?
  public var machine: String?
  /// Where zones 1–5 begin on this machine.
  public var zones: [Int]

  public init(id: String, key: String? = nil, title: String, activity: String, indoor: Bool, steps: [RunStep], startedAt: Double, option: String? = nil, machine: String? = nil, zones: [Int] = []) {
    self.id = id; self.key = key; self.title = title; self.activity = activity; self.indoor = indoor; self.steps = steps; self.startedAt = startedAt
    pausedAt = nil; pausedMs = 0; skipped = 0; self.option = option; self.machine = machine; self.zones = zones
  }

  public var isPaused: Bool { pausedAt != nil }
  public var start: Date { Date(timeIntervalSince1970: startedAt / 1000) }
  public var total: Int { steps.reduce(0) { $0 + $1.s } }
  /// Below zone 1 counts as zone 1, as on the iPhone.
  public var bounds: [Int] { zones.count == 5 ? [0] + zones.dropFirst() : zones }

  /// Seconds moved so far, pauses left out.
  public func active(_ now: Date) -> Int { Swift.max(0, Int((pausedAt ?? now.timeIntervalSince1970 * 1000) - startedAt - Double(pausedMs)) / 1000) }

  public func at(_ now: Date) -> RunPosition { position(active(now) + skipped) }

  /// Which round of the intervals step [index] belongs to, its recovery included; nil outside them. As on the iPhone.
  public func round(at index: Int) -> (round: Int, of: Int)? {
    let work = steps.indices.filter { steps[$0].k == "work" }
    guard work.count > 1, index >= work[0], ["work", "recovery"].contains(steps[index].k) else { return nil }
    return (work.filter { $0 <= index }.count, work.count)
  }

  public func position(_ t: Int) -> RunPosition {
    var start = 0
    for (i, s) in steps.enumerated() {
      if t < start + s.s { return RunPosition(index: i, step: s, secondsIn: t - start, secondsLeft: start + s.s - t, next: i + 1 < steps.count ? steps[i + 1] : nil) }
      start += s.s
    }
    let last = steps.last ?? RunStep(k: "steady", s: 0, z: 2, n: "Easy")
    return RunPosition(index: Swift.max(0, steps.count - 1), step: last, secondsIn: last.s, secondsLeft: 0, over: t - start)
  }

  /// When it ended if it is ended now: a session left paused ended when the pause began.
  public func end(_ now: Date) -> Date { pausedAt.map { Date(timeIntervalSince1970: $0 / 1000) } ?? now }

  /// How hard it was, 1–10, the same as on the iPhone (lib/features/cardio/domain/effort_score.dart): from the time in each heart-rate zone, hard
  /// minutes weighing more; from the zones of the steps that were done when less than half was measured.
  public func effort(zoneSeconds: [Double], end: Date) -> Int? {
    let seconds = Double(active(end))
    guard seconds > 0 else { return nil }
    var time = zoneSeconds.count == 5 ? zoneSeconds : [0, 0, 0, 0, 0]
    if time.reduce(0, +) * 2 < seconds {
      time = [0, 0, 0, 0, 0]
      var left = seconds
      for s in steps {
        let part = Swift.min(left, Double(s.s))
        if part <= 0 { break }
        time[Swift.min(5, Swift.max(1, s.z)) - 1] += part
        left -= part
      }
    }
    let total = time.reduce(0, +)
    guard total > 0 else { return nil }
    let mean = pow(time.enumerated().reduce(0.0) { $0 + $1.element * pow(Double(2 * ($1.offset + 1)), 4) } / total, 0.25)
    return Swift.min(10, Swift.max(1, Int(mean.rounded()) + (seconds < 900 ? -1 : seconds > 3600 ? 1 : 0)))
  }

  mutating func pause(_ at: Double) { if pausedAt == nil { pausedAt = Swift.max(at, startedAt) } }
  mutating func resume(_ at: Double) {
    guard let p = pausedAt else { return }
    pausedMs += Swift.max(0, Int(at - p))
    pausedAt = nil
  }

  /// Under this it was a false start: nothing is kept.
  public static let least = 60
}

// MARK: - what can be started here

public struct Machine: Codable, Equatable, Identifiable, Sendable {
  public var id: String
  public var label: String
  public var activity: String
  public var indoor: Bool
  /// Beats lower than running for the same effort.
  public var offset: Int
  /// Named in the person's plan.
  public var plan: Bool
  public var run: Bool
}

/// One way to do a session. Its heart rates are those of running.
public struct RunOption: Codable, Equatable, Identifiable, Sendable {
  public var id: String
  public var label: String
  public var title: String
  public var machineTitle: String
  public var steps: [RunStep]
  public var minutes: Int { steps.reduce(0) { $0 + $1.s } / 60 }

  public func title(on m: Machine) -> String { m.run ? title : machineTitle }

  public func steps(on m: Machine) -> [RunStep] {
    steps.map {
      var s = $0
      s.lo = s.lo.map { $0 - m.offset }
      s.hi = s.hi.map { $0 - m.offset }
      if !m.run { s.n = s.n == "Run" ? "Faster" : s.n == "Walk" ? "Slower" : s.n }
      return s
    }
  }
}

public struct PlannedCardio: Codable, Equatable, Identifiable, Sendable {
  public var key: String
  public var day: String
  /// yyyy-MM-dd
  public var date: String
  public var machine: String
  public var pick: String?
  public var options: [RunOption]?
  /// The next one, which may be done on a day without a session.
  public var early: Bool?
  public var id: String { key }
  public var picked: RunOption? { options?.first { $0.id == pick } ?? options?.first }
}

/// A session of this week, to look at.
public struct CardioDay: Codable, Equatable, Identifiable, Sendable {
  public var key: String
  public var day: String
  public var date: String
  public var title: String
  public var minutes: Int
  public var done: Bool?
  public var skipped: Bool?
  public var race: Bool?
  public var id: String { key }
}

public struct CardioPlan: Codable, Equatable, Sendable {
  public struct Week: Codable, Equatable, Sendable { public var n: Int; public var of: Int; public var done: Int; public var planned: Int }
  public var title: String?
  public var week: Week?
  public var days: [CardioDay]?
  public var doneToday: Bool
  /// The day the iPhone wrote this.
  public var date: String
  public var sessions: [PlannedCardio]
  public var easy: [RunOption]
  public var machines: [Machine]
  public var zones: [Int]

  /// What can be done on [day]: today's first, then what is still open from before.
  public func open(on day: String) -> [PlannedCardio] {
    let all = sessions.filter { $0.date <= day && !($0.options ?? []).isEmpty }
    return all.filter { $0.date == day } + all.filter { $0.date != day }
  }

  /// The session Start is for on [day]: what is open, else the next one when it may be done early. Nil: an easy one.
  public func offer(on day: String) -> PlannedCardio? {
    if let s = open(on: day).first { return s }
    if doneToday && date == day { return nil }
    return sessions.first { $0.early == true && $0.date > day && !($0.options ?? []).isEmpty }
  }

  /// What the week's list starts when [d] is tapped: any session still open; a race only from its day on.
  public func startable(_ d: CardioDay, on day: String) -> PlannedCardio? {
    if d.done == true || d.skipped == true || (d.race == true && d.date > day) { return nil }
    return sessions.first { $0.key == d.key && !($0.options ?? []).isEmpty }
  }

  /// The easy session offered first.
  public var usual: RunOption? { easy.first { $0.id == "30" } ?? easy.first }

  /// The machines of the plan first.
  public var ordered: [Machine] { machines.filter { $0.plan } + machines.filter { !$0.plan } }

  public func run(_ o: RunOption, on m: Machine, key: String?, now: Date, id: String = "c-" + UUID().uuidString.lowercased()) -> CardioRun {
    CardioRun(id: id, key: key, title: o.title(on: m), activity: m.activity, indoor: m.indoor, steps: o.steps(on: m), startedAt: (now.timeIntervalSince1970 * 1000).rounded(),
              option: key == nil ? nil : o.id, machine: m.id, zones: zones.map { $0 - m.offset })
  }
}

// MARK: - while it runs

/// How the heart rate kept to the plan: seconds with a range, in it, and over it.
public struct RunLog: Codable, Equatable, Sendable {
  public private(set) var target = 0.0
  public private(set) var inRange = 0.0
  public private(set) var above = 0.0
  private var last: HeartLog.Sample?
  private var step: Int?

  public init() {}

  /// Call before the reading goes to the heart log. The time since the last one belongs to that one and to the step it fell in.
  public mutating func add(_ bpm: Double, at date: Date, run: CardioRun) {
    let t = date.timeIntervalSince1970
    if let l = last, t <= l.t { return }
    if let l = last, let i = step, run.steps.indices.contains(i), t - l.t <= HeartLog.gap {
      let s = run.steps[i], dt = t - l.t, p = s.pace(l.bpm)
      // Warming up, walking and cooling down have nothing to hit: only the working steps count.
      if p != .none, s.z >= 2 {
        target += dt
        // A hard step is met by going over it; only an easy one can be done too hard.
        if p == .right || (p == .high && s.z >= 3) { inRange += dt }
        if p == .high && s.z < 3 { above += dt }
      }
    }
    last = HeartLog.Sample(t: t, bpm: bpm)
    let p = run.at(date)
    step = p.isOver ? nil : p.index
  }

  /// Nothing is counted across a pause.
  public mutating func pause() { last = nil; step = nil }
}

public enum RunCue: Equatable, Sendable { case step(RunStep), tick, slower, faster, done }

/// What the Watch says without being looked at: each new step, three taps before it, and when the heart rate has been out of the range for a
/// while. Quiet about the range in the first minute of a step and in short steps, because the heart answers late.
public struct RunCoach: Codable, Equatable, Sendable {
  private var index: Int?
  private var over = false
  private var left = 0
  private var outSince: Int?
  private var saidAt: Int?

  public init() {}

  public mutating func hear(_ run: CardioRun, bpm: Double?, now: Date) -> RunCue? {
    guard !run.isPaused else { return nil }
    let p = run.at(now), t = run.active(now)
    let first = index == nil
    if p.isOver {
      defer { over = true; index = p.index }
      return over || first ? nil : .done
    }
    if p.index != index {
      index = p.index; left = p.secondsLeft; outSince = nil; saidAt = nil
      return first ? nil : .step(p.step)
    }
    defer { left = p.secondsLeft }
    if p.secondsLeft <= 3, p.secondsLeft < left, p.step.s >= 10 { return .tick }
    guard p.step.s >= 120, p.secondsIn >= 60, p.secondsLeft > 10 else { outSince = nil; return nil }
    let pace = p.step.pace(bpm)
    // Over a hard range is allowed; it is what hard is for.
    guard pace == .low || (pace == .high && p.step.z < 5) else { outSince = nil; return nil }
    if outSince == nil { outSince = t }
    guard let o = outSince, t - o >= 15, saidAt.map({ t - $0 >= 45 }) ?? true else { return nil }
    saidAt = t
    return pace == .high ? .slower : .faster
  }
}
