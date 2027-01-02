import Foundation

/// The Watch's view of the workout: the iPhone's last word, with everything done here since then on top. Pure logic, written to disk after
/// every change.
///
/// There is one rule: what is on screen = the iPhone's state + the commands it has not confirmed. A set logged here shows at once, survives the
/// iPhone being away for the whole workout, and is never counted twice, because a confirmed command leaves the queue in the same message
/// that brings its result.
public struct Deck: Codable, Equatable, Sendable {
  public private(set) var live = LiveState()
  public private(set) var plan: Plan?
  /// A workout started here that the iPhone has not taken over yet.
  public private(set) var local: WatchSession?
  public private(set) var outbox: [Command] = []
  private var seq = 0

  public init() {}

  // MARK: reading

  public var session: WatchSession? {
    guard var s = local ?? live.active ?? live.cardio.map(WatchSession.init(run:)) else { return nil }
    for c in outbox where s.isCalled(c.sid) {
      if [.finish, .discard, .cardioFinish, .cardioDiscard].contains(c.op) { return nil }
      Self.apply(c, to: &s)
    }
    return s
  }

  /// How the workout called [id] ended, if the iPhone ended it.
  public func ending(of id: String) -> Ending? {
    guard let last = live.last, last.sid == id || last.client == id else { return nil }
    return last
  }

  // MARK: the iPhone's word

  /// Takes a newer state. An older one arriving late is ignored.
  @discardableResult
  public mutating func receive(_ state: LiveState) -> Bool {
    guard state.v <= watchProtocol, state.rev > live.rev else { return false }
    live = state
    let acked = Set(state.acked)
    let started = outbox.first { $0.op == .start || $0.op == .cardioStart }
    outbox.removeAll { acked.contains($0.id) }
    // The iPhone knows the workout started here: from now on it is the iPhone's.
    if let l = local, let started, started.client == l.client, acked.contains(started.id) { local = nil }
    if let l = local, state.active?.client == l.client || state.cardio?.id == l.client || state.last?.client == l.client { local = nil }
    return true
  }

  public mutating func receive(_ plan: Plan) { if plan.v <= watchProtocol { self.plan = plan } }

  // MARK: what is done here

  @discardableResult
  public mutating func add(_ command: Command, now: Date = Date()) -> Command {
    var c = command
    seq += 1
    c.seq = seq
    c.at = (now.timeIntervalSince1970 * 1000).rounded()
    // Only the last word on a set's numbers matters.
    if c.op == .edit { outbox.removeAll { $0.op == .edit && $0.set == c.set && $0.sid == c.sid } }
    if c.op == .setting { outbox.removeAll { $0.op == .setting } }
    outbox.append(c)
    return c
  }

  @discardableResult
  public mutating func start(_ routine: Routine, now: Date = Date()) -> WatchSession? {
    guard session == nil else { return nil }
    let client = UUID().uuidString
    var c = Command(op: .start)
    c.client = client
    c.routine = routine.id
    c.name = routine.name
    let sent = add(c, now: now)
    local = WatchSession(name: routine.name, client: client, startedAt: sent.at, exercises: routine.exercises, order: routine.order)
    return local
  }

  /// Starts a cardio session here.
  @discardableResult
  public mutating func start(_ run: CardioRun, now: Date = Date()) -> WatchSession? {
    guard session == nil else { return nil }
    var c = Command(op: .cardioStart, sid: run.id)
    c.client = run.id
    c.run = run
    add(c, now: now)
    local = WatchSession(run: run)
    return local
  }

  public mutating func pauseRun(now: Date = Date()) {
    if let s = session, let r = s.run, !r.isPaused { add(Command(op: .cardioPause, sid: s.id), now: now) }
  }

  public mutating func resumeRun(now: Date = Date()) {
    if let s = session, let r = s.run, r.isPaused { add(Command(op: .cardioResume, sid: s.id), now: now) }
  }

  /// On to the next step. False when there is none left.
  @discardableResult
  public mutating func skipStep(now: Date = Date()) -> Bool {
    guard let s = session, let p = s.run?.at(now), !p.isOver else { return false }
    var c = Command(op: .cardioSkip, sid: s.id)
    c.by = p.secondsLeft
    add(c, now: now)
    return true
  }

  @discardableResult
  public mutating func log(_ key: String, weight: Double, reps: Int, effort: Int?, why: String? = nil, now: Date = Date()) -> Bool {
    guard let s = session, let p = s.position(of: key), !s.exercises[p.ex].sets[p.set].isDone else { return false }
    let ex = s.exercises[p.ex], set = ex.sets[p.set]
    var c = Command(op: .log, sid: s.id)
    c.set = set.k; c.ex = ex.k; c.x = ex.x; c.kind = set.kind; c.w = weight; c.r = reps; c.e = set.e == nil ? nil : effort; c.why = why
    outbox.removeAll { $0.op == .edit && $0.set == set.k }
    add(c, now: now)
    return true
  }

  public mutating func edit(_ key: String, weight: Double, reps: Int, effort: Int?, now: Date = Date()) {
    guard let s = session, let p = s.position(of: key) else { return }
    let set = s.exercises[p.ex].sets[p.set]
    guard set.w != weight || set.r != reps || set.e != effort else { return }
    var c = Command(op: .edit, sid: s.id)
    c.set = set.k; c.w = weight; c.r = reps; c.e = set.e == nil ? nil : effort
    add(c, now: now)
  }

  /// Takes back the last set logged and returns its key.
  public mutating func undo(now: Date = Date()) -> String? {
    guard let s = session, let last = s.sets.filter({ $0.isDone }).max(by: { ($0.at ?? 0) < ($1.at ?? 0) }) else { return nil }
    var c = Command(op: .unlog, sid: s.id)
    c.set = last.k
    add(c, now: now)
    return last.k
  }

  public mutating func addSet(to exercise: Int, now: Date = Date()) -> String? {
    guard let s = session, s.exercises.indices.contains(exercise) else { return nil }
    var c = Command(op: .addSet, sid: s.id)
    c.ex = s.exercises[exercise].k
    add(c, now: now)
    return session?.exercises[exercise].sets.last?.k
  }

  /// A Yellow or Red day to last time's weights, or back to the lighter plan: every exercise, or only [exercise].
  public mutating func feelGood(_ full: Bool, exercise: Int? = nil, now: Date = Date()) {
    guard let s = session, s.run == nil else { return }
    var c = Command(op: .day, sid: s.id)
    c.full = full
    if let i = exercise { guard s.exercises.indices.contains(i) else { return }; c.ex = s.exercises[i].k }
    add(c, now: now)
  }

  public mutating func adjustRest(by seconds: Int, now: Date = Date()) {
    guard let s = session, s.restEnd != nil else { return }
    var c = Command(op: .rest, sid: s.id)
    c.by = seconds
    add(c, now: now)
  }

  public mutating func skipRest(now: Date = Date()) {
    guard let s = session, s.restEnd != nil else { return }
    add(Command(op: .skipRest, sid: s.id), now: now)
  }

  /// Ends the workout here. [recording]: the Watch saves it to Health.
  public mutating func finish(recording: Bool, now: Date = Date()) {
    guard let s = session else { return }
    var c = Command(op: s.run == nil ? .finish : .cardioFinish, sid: s.id)
    c.rec = recording
    add(c, now: now)
  }

  public mutating func discard(now: Date = Date()) {
    guard let s = session else { return }
    add(Command(op: s.run == nil ? .discard : .cardioDiscard, sid: s.id), now: now)
  }

  public mutating func setSaver(_ on: Bool, now: Date = Date()) {
    live.saver = on
    var c = Command(op: .setting)
    c.saver = on
    add(c, now: now)
  }

  public var saver: Bool { outbox.last { $0.op == .setting }?.saver ?? live.saver }

  // MARK: a command's effect

  static func apply(_ c: Command, to s: inout WatchSession) {
    switch c.op {
    case .log:
      guard let key = c.set, let p = s.position(of: key) else { return }
      write(c, to: &s.exercises[p.ex].sets[p.set])
      s.exercises[p.ex].sets[p.set].done = true
      s.exercises[p.ex].sets[p.set].at = c.at
      let rest = s.exercises[p.ex].sets[p.set].rest
      s.restEnd = rest > 0 ? c.at + Double(rest) * 1000 : nil
      s.restTotal = rest > 0 ? rest : nil
    case .edit:
      if let key = c.set, let p = s.position(of: key) { write(c, to: &s.exercises[p.ex].sets[p.set]) }
    case .unlog:
      guard let key = c.set, let p = s.position(of: key) else { return }
      s.exercises[p.ex].sets[p.set].done = false
      s.exercises[p.ex].sets[p.set].at = nil
      s.restEnd = nil
      s.restTotal = nil
    case .addSet:
      guard let i = s.exercises.firstIndex(where: { $0.k == c.ex || $0.a == c.ex }) else { return }
      let e = s.exercises[i], n = e.sets.filter { $0.kind == .working }.count + 1, last = e.sets.last { $0.kind == .working }
      let name = "\(e.a):s\(n)"
      s.exercises[i].sets.append(WatchSet(k: name, a: name, w: last?.w ?? 0, r: last?.r ?? 8, min: last?.min, max: last?.max, e: last?.e ?? 2, rest: last?.rest ?? 90, over: last?.over, short: last?.short))
      if let before = e.sets.last, let at = s.order.firstIndex(where: { before.matches($0) }) { s.order.insert(name, at: at + 1) } else { s.order.append(name) }
    case .day:
      let full = c.full ?? false, to = full ? "full" : "lighter"
      for i in s.exercises.indices where s.exercises[i].day != nil && s.exercises[i].day != to && (c.ex == nil || s.exercises[i].k == c.ex || s.exercises[i].a == c.ex) {
        var gone: [WatchSet] = [], open = false
        for j in s.exercises[i].sets.indices {
          var x = s.exercises[i].sets[j]
          if x.kind == .working { open = !x.isDone }
          // The drop of a lighter set goes with it; the iPhone brings it back with the lighter plan.
          if full, open, !x.isDone, x.half != nil { gone.append(x) }
          guard !x.isDone, let o = x.alt else { continue }
          x.alt = OtherSet(w: x.w, r: x.r, e: x.e)
          x.w = o.w; x.r = o.r
          if x.e != nil { x.e = o.e ?? x.e }
          x.rest = o.rest ?? x.rest
          s.exercises[i].sets[j] = x
        }
        s.exercises[i].sets.removeAll { x in gone.contains { $0.a == x.a } }
        s.order.removeAll { key in gone.contains { $0.matches(key) } }
        s.exercises[i].day = to
      }
    case .rest:
      guard let end = s.restEnd else { return }
      let next = end + Double(c.by ?? 0) * 1000
      s.restEnd = next > c.at ? next : nil
      s.restTotal = s.restEnd == nil ? nil : Swift.max(1, (s.restTotal ?? 0) + (c.by ?? 0))
    case .skipRest:
      s.restEnd = nil
      s.restTotal = nil
    case .cardioPause: s.run?.pause(c.at)
    case .cardioResume: s.run?.resume(c.at)
    case .cardioSkip: s.run?.skipped += Swift.max(0, c.by ?? 0)
    case .cardioStart, .cardioFinish, .cardioDiscard: break
    case .start, .finish, .discard, .record, .recording, .setting: break
    }
  }

  private static func write(_ c: Command, to set: inout WatchSet) {
    if let w = c.w { set.w = w }
    if let r = c.r { set.r = r }
    if let e = c.e, set.e != nil { set.e = e }
  }
}

/// The weights that exist for an exercise; the Digital Crown moves along them.
public enum WeightGrid {
  public static func moved(_ w: Double, by steps: Int, on grid: [Double]) -> Double {
    guard steps != 0 else { return w }
    guard grid.count > 1 else { return Swift.max(0, w + Double(steps) * 2.5) }
    let v = grid.sorted()
    // A weight between two that exist moves to the neighbour on that side first.
    let at: Int
    if let exact = v.firstIndex(where: { abs($0 - w) < 0.01 }) { at = exact + steps }
    else if steps > 0 { at = (v.firstIndex { $0 > w } ?? v.count - 1) + steps - 1 }
    else { at = (v.lastIndex { $0 < w } ?? 0) + steps + 1 }
    // Past the end of the list, keep going by its last step.
    if at >= v.count { return v[v.count - 1] + Double(at - v.count + 1) * (v[v.count - 1] - v[v.count - 2]) }
    return v[Swift.max(0, at)]
  }
}

public enum Show {
  public static func weight(_ w: Double) -> String {
    let v = (abs(w) * 100).rounded() / 100
    return v == v.rounded() ? String(Int(v)) : String(format: "%g", v)
  }

  /// "80 kg × 8", "8 reps", "30 s".
  public static func target(_ s: WatchSet) -> String {
    let load = s.w == 0 ? "" : "\(weight(s.w)) kg\(s.w < 0 ? " assist" : "") × "
    if s.kind == .hold { return load + "\(s.r) s" }
    return load.isEmpty ? "\(s.r) reps" : load + "\(s.r)"
  }

  public static func km(_ metres: Double) -> String { String(format: "%.2f", metres / 1000) }

  public static func clock(_ seconds: Int) -> String {
    let s = Swift.max(0, seconds)
    return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
  }
}
