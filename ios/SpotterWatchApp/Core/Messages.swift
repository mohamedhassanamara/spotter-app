import Foundation

// What the iPhone and the Watch say to each other: the same names as lib/features/watch/domain/watch_protocol.dart (docs/WATCH.md).

public let watchProtocol = 1

public enum SetKind: String, Codable, Sendable { case working, warmup, drop, myo, hold }

/// A set as the day's other plan has it (`WatchExercise.day`). `rest` only where it changes.
public struct OtherSet: Codable, Equatable, Sendable {
  public var w: Double
  public var r: Int
  public var e: Int?
  public var rest: Int?
  public init(w: Double, r: Int, e: Int? = nil, rest: Int? = nil) { self.w = w; self.r = r; self.e = e; self.rest = rest }
}

public struct WatchSet: Codable, Equatable, Sendable {
  /// The iPhone's id, or the shared name while it has none.
  public var k: String
  /// The name both sides can work out: routine row, kind and number ("r12:s2").
  public var a: String
  public var kind: SetKind
  public var w: Double
  public var r: Int
  public var min: Int?
  public var max: Int?
  /// Reps left at the end: 0 (failure), 1, 2, 3 or more. Nil where effort is not asked.
  public var e: Int?
  /// The rest after it, in seconds.
  public var rest: Int
  public var done: Bool?
  public var at: Double?
  /// Heavier than this and at fewer reps than `short` asks why.
  public var over: Double?
  public var short: Int?
  /// Yellow and Red days: this set in the other plan. Nil when it stays as it is.
  public var alt: OtherSet?
  /// 1 = the drop that finishes a lighter set, 2 = its second half after a short pause. Both belong to the lighter plan only.
  public var half: Int?

  public init(k: String, a: String, kind: SetKind = .working, w: Double, r: Int, min: Int? = nil, max: Int? = nil, e: Int? = nil, rest: Int = 0, done: Bool? = nil, at: Double? = nil, over: Double? = nil, short: Int? = nil, alt: OtherSet? = nil, half: Int? = nil) {
    self.alt = alt; self.half = half
    self.k = k; self.a = a; self.kind = kind; self.w = w; self.r = r; self.min = min; self.max = max; self.e = e
    self.rest = rest; self.done = done; self.at = at; self.over = over; self.short = short
  }

  public var isDone: Bool { done ?? false }
  public func matches(_ key: String) -> Bool { k == key || a == key }

  public func needsReason(weight: Double, reps: Int) -> Bool {
    guard kind == .working, let over, let short else { return false }
    return weight > over + 1e-6 && reps < short
  }
}

public struct Load: Codable, Equatable, Sendable {
  public var w: Double
  public var r: Int
  public init(w: Double, r: Int) { self.w = w; self.r = r }
}

public struct WatchExercise: Codable, Equatable, Sendable {
  public var k: String
  public var a: String
  /// The library id.
  public var x: String
  public var n: String
  public var ss: String?
  public var tip: String?
  public var grid: [Double]
  public var last: [Load]
  public var sets: [WatchSet]
  /// A Yellow or Red day: "lighter", or "full" for last time's weights. Nil when there is nothing to choose.
  public var day: String?

  public init(k: String, a: String, x: String, n: String, ss: String? = nil, tip: String? = nil, grid: [Double] = [], last: [Load] = [], sets: [WatchSet], day: String? = nil) {
    self.day = day
    self.k = k; self.a = a; self.x = x; self.n = n; self.ss = ss; self.tip = tip; self.grid = grid; self.last = last; self.sets = sets
  }

  public var isDone: Bool { !sets.contains { !$0.isDone } }
  /// Open sets can still go to the other plan.
  public var canSwitch: Bool { day != nil && sets.contains { !$0.isDone && $0.alt != nil } }
}

public struct WatchSession: Codable, Equatable, Sendable {
  public var name: String
  public var sid: String?
  /// The id the Watch gave a workout it started.
  public var client: String?
  public var startedAt: Double?
  public var exercises: [WatchExercise]
  /// The order sets are done in, supersets alternating.
  public var order: [String]
  public var restEnd: Double?
  public var restTotal: Int?
  /// A cardio session: no exercises, but steps on a clock.
  public var run: CardioRun?

  public init(name: String, sid: String? = nil, client: String? = nil, startedAt: Double? = nil, exercises: [WatchExercise], order: [String], restEnd: Double? = nil, restTotal: Int? = nil) {
    self.name = name; self.sid = sid; self.client = client; self.startedAt = startedAt; self.exercises = exercises; self.order = order
    self.restEnd = restEnd; self.restTotal = restTotal
  }

  public init(run: CardioRun) {
    self.init(name: run.title, client: run.id, startedAt: run.startedAt, exercises: [], order: [])
    self.run = run
  }

  /// Something was done that is worth keeping.
  public func isWorthKeeping(_ now: Date) -> Bool { run.map { $0.active(now) >= CardioRun.least } ?? (doneCount > 0) }

  /// How the session is called in commands.
  public var id: String { client ?? sid ?? "" }
  public func isCalled(_ key: String?) -> Bool { key != nil && (key == client || key == sid) }
  public var start: Date { Date(timeIntervalSince1970: (startedAt ?? 0) / 1000) }

  public var sets: [WatchSet] { exercises.flatMap { $0.sets } }
  public var workingSets: [WatchSet] { sets.filter { $0.kind != .warmup } }
  public var doneCount: Int { workingSets.filter { $0.isDone }.count }
  public var openCount: Int { sets.filter { !$0.isDone }.count }
  /// The open sets of a Yellow or Red day follow last time's weights; nil when there is nothing left to choose.
  public var feelsGood: Bool? {
    let open = exercises.filter { $0.canSwitch }
    return open.isEmpty ? nil : open.allSatisfy { $0.day == "full" }
  }
  public var volume: Double { workingSets.filter { $0.isDone && $0.kind != .hold }.reduce(0) { $0 + Swift.max(0, $1.w) * Double($1.r) } }

  public func position(of key: String) -> (ex: Int, set: Int)? {
    for (i, e) in exercises.enumerated() { if let j = e.sets.firstIndex(where: { $0.matches(key) }) { return (i, j) } }
    return nil
  }

  /// The set to do next: the first open one after the last set done, else the first open one.
  public var nextKey: String? {
    let ordered = order.compactMap { key in position(of: key).map { exercises[$0.ex].sets[$0.set] } }
    let latest = ordered.enumerated().filter { $0.element.isDone }.max { ($0.element.at ?? 0) < ($1.element.at ?? 0) }?.offset
    if let latest, let next = ordered[(latest + 1)...].first(where: { !$0.isDone }) { return next.k }
    return ordered.first { !$0.isDone }?.k ?? sets.first { !$0.isDone }?.k
  }

  /// "Set 2 of 4", "Warm-up 1 of 2", "Drop set".
  public func label(ex: Int, set: Int) -> String {
    let all = exercises[ex].sets, s = all[set]
    switch s.kind {
    case .working, .warmup:
      let same = all.filter { $0.kind == s.kind }
      let n = all[0...set].filter { $0.kind == s.kind }.count
      return "\(s.kind == .warmup ? "Warm-up" : "Set") \(n) of \(same.count)"
    case .drop: return s.half == 2 ? "Go on, same weight" : "Drop set"
    case .myo: return "Myo-reps"
    case .hold: return "Hold"
    }
  }

  /// How hard it was, 1–10, from the effort of its working sets.
  public var effortScore: Int? {
    let e = sets.filter { $0.isDone && $0.kind == .working }.compactMap { $0.e }
    guard !e.isEmpty else { return nil }
    return Swift.min(10, Swift.max(1, Int((e.reduce(0) { $0 + 10 - Double(Swift.min($1, 3)) } / Double(e.count)).rounded())))
  }
}

public struct Routine: Codable, Equatable, Identifiable, Sendable {
  public var id: Int
  public var name: String
  public var minutes: Int
  public var exercises: [WatchExercise]
  public var order: [String]
  public init(id: Int, name: String, minutes: Int = 0, exercises: [WatchExercise], order: [String]) {
    self.id = id; self.name = name; self.minutes = minutes; self.exercises = exercises; self.order = order
  }
  public var setCount: Int { exercises.reduce(0) { $0 + $1.sets.filter { $0.kind != .warmup }.count } }
}

/// The streak on [day], as the home screen widgets get it.
public struct StreakInfo: Codable, Equatable, Sendable {
  public var days: Int
  public var day: String
  public var trained: Bool
  public var chance: String?
  public var trainedDays: [String]
}

/// The app theme's colors, 0xAARRGGBB.
public struct ThemeColors: Codable, Equatable, Sendable {
  public var accent: UInt32
  public var onAccent: UInt32
  public var warm: UInt32
  public var streak: UInt32
  public var dark: Bool
  public init(accent: UInt32 = 0xFF7EF29A, onAccent: UInt32 = 0xFF0B1A10, warm: UInt32 = 0xFFFFC145, streak: UInt32 = 0xFFFF8A3D, dark: Bool = true) {
    self.accent = accent; self.onAccent = onAccent; self.warm = warm; self.streak = streak; self.dark = dark
  }
}

public struct Plan: Codable, Equatable, Sendable {
  public var v: Int
  public var streak: StreakInfo?
  public var next: Int?
  public var routines: [Routine]
  public var cardio: CardioPlan?
  public init(v: Int = watchProtocol, next: Int? = nil, routines: [Routine], cardio: CardioPlan? = nil) { self.v = v; self.next = next; self.routines = routines; self.cardio = cardio }
  /// The next workout first, then the others in their order.
  public var ordered: [Routine] { routines.filter { $0.id == next } + routines.filter { $0.id != next } }
}

public struct Reason: Codable, Equatable, Identifiable, Sendable {
  public var id: String
  public var label: String
  public init(id: String, label: String) { self.id = id; self.label = label }
}

/// How the last workout ended on the iPhone, and what it earned.
public struct Ending: Codable, Equatable, Sendable {
  public var sid: String
  public var client: String?
  public var outcome: String
  /// The iPhone leaves Apple Health to the Watch.
  public var rec: Bool?
  public var end: Double?
  public var xp: Int?
  public var prs: Int?
  public var streak: Int?
  public var level: Int?
  public var rank: String?
  public init(sid: String, client: String? = nil, outcome: String, rec: Bool? = nil, end: Double? = nil, xp: Int? = nil, prs: Int? = nil, streak: Int? = nil, level: Int? = nil, rank: String? = nil) {
    self.sid = sid; self.client = client; self.outcome = outcome; self.rec = rec; self.end = end; self.xp = xp; self.prs = prs; self.streak = streak; self.level = level; self.rank = rank
  }
  public var finished: Bool { outcome == "finished" }
}

public struct LiveState: Codable, Equatable, Sendable {
  public var v: Int
  public var rev: Double
  public var palette: ThemeColors?
  public var saver: Bool
  public var haptics: Bool
  public var follow: Bool
  public var reasons: [Reason]
  /// The lower bound of heart-rate zones 1–5; empty when unknown.
  public var zones: [Int]
  public var active: WatchSession?
  public var cardio: CardioRun?
  public var last: Ending?
  public var acked: [String]

  public init(v: Int = watchProtocol, rev: Double = 0, saver: Bool = false, haptics: Bool = true, follow: Bool = true, reasons: [Reason] = [], zones: [Int] = [], active: WatchSession? = nil, cardio: CardioRun? = nil, last: Ending? = nil, acked: [String] = []) {
    self.v = v; self.rev = rev; self.saver = saver; self.haptics = haptics; self.follow = follow; self.reasons = reasons; self.zones = zones
    self.active = active; self.cardio = cardio; self.last = last; self.acked = acked
  }
}

/// Something done on the Watch, on its way to the iPhone.
public struct Command: Codable, Equatable, Sendable {
  public enum Op: String, Codable, Sendable { case start, log, unlog, edit, addSet, day, rest, skipRest, finish, discard, recording, record, setting
    case cardioStart, cardioPause, cardioResume, cardioSkip, cardioFinish, cardioDiscard }
  public var id: String
  public var seq: Int
  public var op: Op
  public var at: Double
  public var sid: String?
  public var client: String?
  public var routine: Int?
  public var name: String?
  public var set: String?
  public var ex: String?
  public var x: String?
  public var kind: SetKind?
  public var w: Double?
  public var r: Int?
  public var e: Int?
  public var why: String?
  public var by: Int?
  public var rec: Bool?
  public var saver: Bool?
  /// `day`: last time's weights (true) or the lighter plan; of exercise `ex`, or of all.
  public var full: Bool?
  public var run: CardioRun?
  // What was recorded.
  public var saved: Bool?
  public var avg: Int?
  public var max: Int?
  public var kcal: Int?
  public var secs: Int?
  public var hr: [Int]?
  public var zones: [Int]?
  public var metres: Int?
  /// Seconds with a heart-rate range, in it, and over it.
  public var tgt: Int?
  public var `in`: Int?
  public var abv: Int?

  public init(op: Op, sid: String? = nil) { id = UUID().uuidString; seq = 0; self.op = op; at = 0; self.sid = sid }
}
