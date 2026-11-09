import Foundation

public enum Field: String, Codable { case weight, reps }

/// A set the person logged. `effort` is reps in reserve: 0 = to failure, 1, 2, 3 (meaning "3 or more").
public struct LoggedSet: Codable, Equatable {
  public var exercise: Int
  public var warmup: Bool
  public var weight: Double
  public var reps: Int
  public var effort: Int?
  public var drop: Bool
  public var at: Date
}

/// A set in the plan: prefilled from the phone's prescription, then logged, skipped or left.
public struct PlannedSet: Codable, Equatable {
  public var warmup: Bool
  public var drop: Bool
  public var weight: Double
  public var reps: Int
  public var repMin: Int?
  public var repMax: Int?
  public var rir: Int?
  public var logged: LoggedSet?
  public var skipped: Bool

  public var pending: Bool { logged == nil && !skipped }
}

public struct SessionExercise: Codable, Equatable {
  public var spec: ExerciseSpec
  public var sets: [PlannedSet]
}

public struct RestState: Codable, Equatable {
  public var endsAt: Date
  public var total: Int
}

public struct SetPosition: Codable, Equatable { public var ex: Int; public var set: Int }

/// A strength workout on the Watch: the plan from the phone, the cursor, the draft numbers on screen, the rest timer. Pure logic (no HealthKit,
/// no UI), written to disk after every change so a crash loses nothing (`Codable`). Superset members alternate; rest follows the round.
public struct StrengthSession: Codable, Equatable {
  public let uuid: String
  public let routineId: Int
  public let routineName: String
  public let startedAt: Date
  public private(set) var exercises: [SessionExercise]
  public private(set) var cursor: SetPosition
  public private(set) var rest: RestState?
  public var draftWeight: Double
  public var draftReps: Int
  public var draftEffort: Int?
  public var focus: Field = .weight
  private var order: [SetPosition] = []

  public init(routine: RoutineSpec, uuid: String = UUID().uuidString, now: Date) {
    self.uuid = uuid
    routineId = routine.id
    routineName = routine.name
    startedAt = now
    exercises = routine.exercises.map { spec in
      var sets: [PlannedSet] = spec.warmups.map { PlannedSet(warmup: true, drop: false, weight: $0.w, reps: $0.r, repMin: nil, repMax: nil, rir: nil, logged: nil, skipped: false) }
      var working = spec.sets
      if working.isEmpty {
        // No prescription (an exercise added without one): three sets from last time, or empty.
        let base = spec.prev.last
        working = Array(repeating: SetSpec(w: base?.w ?? 0, r: base?.r ?? spec.repMin, min: spec.repMin, max: spec.repMax, rir: spec.rir), count: 3)
      }
      sets += working.map { PlannedSet(warmup: false, drop: false, weight: $0.w, reps: $0.r, repMin: $0.min, repMax: $0.max, rir: $0.rir ?? spec.rir, logged: nil, skipped: false) }
      return SessionExercise(spec: spec, sets: sets)
    }
    cursor = SetPosition(ex: 0, set: 0)
    draftWeight = 0
    draftReps = 0
    draftEffort = nil
    if let p = firstPending() { cursor = p }
    loadDraft()
  }

  // MARK: reading

  public var currentExercise: SessionExercise { exercises[cursor.ex] }
  public var currentSet: PlannedSet { exercises[cursor.ex].sets[cursor.set] }
  public var grid: WeightGrid {
    let g = WeightGrid(currentExercise.spec.grid)
    return g.isEmpty ? .fallback : g
  }

  public var isFinished: Bool { !exercises.contains { $0.sets.contains { $0.pending } } }

  /// "Set 2/3": the number among the exercise's working sets (drops and warm-ups are not counted), and how many there are.
  public var setNumber: Int {
    let sets = currentExercise.sets
    let upTo = sets[0...cursor.set]
    return max(1, upTo.filter { !$0.warmup && !$0.drop }.count)
  }
  public var setsTotal: Int { max(1, currentExercise.sets.filter { !$0.warmup && !$0.drop }.count) }

  public var loggedSets: [LoggedSet] { exercises.flatMap { $0.sets.compactMap { $0.logged } }.sorted { $0.at < $1.at } }
  public var workingSetCount: Int { loggedSets.filter { !$0.warmup }.count }
  public var volume: Double { loggedSets.filter { !$0.warmup }.reduce(0) { $0 + $1.weight * Double($1.reps) } }
  public var canUndo: Bool { !order.isEmpty }

  /// PREV for the current set: the same position in the last session (or its last set when this one has more).
  public var prevForCurrent: PrevSet? {
    let prev = currentExercise.spec.prev
    guard !prev.isEmpty, !currentSet.warmup else { return nil }
    let idx = max(0, setNumber - 1)
    return idx < prev.count ? prev[idx] : prev.last
  }

  // MARK: editing the numbers

  /// Digital Crown: moves the focused field by [detents] (weight along the gym's weights, reps by one).
  public mutating func adjust(by detents: Int) {
    switch focus {
    case .weight: draftWeight = grid.moved(draftWeight, by: detents)
    case .reps: draftReps = min(999, max(0, draftReps + detents))
    }
  }

  public mutating func toggleFocus() { focus = focus == .weight ? .reps : .weight }

  /// Effort chip: F → 1 → 2 → 3+ → F. Warm-ups have none.
  public mutating func cycleEffort() {
    guard !currentSet.warmup else { return }
    draftEffort = ((draftEffort ?? -1) + 1) % 4
  }

  private mutating func loadDraft() {
    let s = currentSet
    draftWeight = s.weight
    draftReps = s.reps
    draftEffort = s.warmup ? nil : (s.logged?.effort ?? min(3, max(0, s.rir ?? currentExercise.spec.rir)))
  }

  // MARK: logging

  /// ✓: logs the current set with the draft numbers, starts the rest, moves on. Nil when there is nothing pending at the cursor.
  @discardableResult
  public mutating func complete(now: Date) -> LoggedSet? {
    guard exercises.indices.contains(cursor.ex), exercises[cursor.ex].sets.indices.contains(cursor.set), currentSet.pending else { return nil }
    let done = cursor
    let s = currentSet
    let logged = LoggedSet(exercise: done.ex, warmup: s.warmup, weight: draftWeight, reps: draftReps, effort: s.warmup ? nil : draftEffort, drop: s.drop, at: now)
    exercises[done.ex].sets[done.set].logged = logged
    order.append(done)
    let (restSeconds, moved) = advance(from: done)
    rest = restSeconds > 0 ? RestState(endsAt: now.addingTimeInterval(Double(restSeconds)), total: restSeconds) : nil
    _ = moved
    return logged
  }

  /// Skip the current set: it is not logged.
  public mutating func skipSet() {
    guard currentSet.pending else { return }
    let at = cursor
    exercises[at.ex].sets[at.set].skipped = true
    rest = nil
    _ = advance(from: at)
  }

  /// Takes back the last logged set: it is pending again, with the numbers it was logged with, and the cursor returns to it.
  @discardableResult
  public mutating func undoLast() -> Bool {
    guard let last = order.popLast() else { return false }
    let l = exercises[last.ex].sets[last.set].logged
    exercises[last.ex].sets[last.set].logged = nil
    exercises[last.ex].sets[last.set].skipped = false
    if exercises[last.ex].sets[last.set].drop, let l { exercises[last.ex].sets[last.set].weight = l.weight }
    cursor = last
    rest = nil
    loadDraft()
    if let l {
      draftWeight = l.weight
      draftReps = l.reps
      draftEffort = l.effort
    }
    return true
  }

  /// Adds a working set to the current exercise (copying the last one) and goes to it.
  public mutating func addSet() {
    let ex = cursor.ex
    let last = exercises[ex].sets.last { !$0.warmup && !$0.drop }
    let w = last?.logged?.weight ?? last?.weight ?? draftWeight
    let r = last?.logged?.reps ?? last?.reps ?? draftReps
    exercises[ex].sets.append(PlannedSet(warmup: false, drop: false, weight: w, reps: r, repMin: last?.repMin, repMax: last?.repMax, rir: last?.rir, logged: nil, skipped: false))
    cursor = SetPosition(ex: ex, set: exercises[ex].sets.count - 1)
    rest = nil
    loadDraft()
  }

  /// "Add drop": a set 20% lighter (on your weights) right after the last logged set of this exercise, reps as in that set.
  public mutating func addDrop() {
    let ex = cursor.ex
    guard let k = exercises[ex].sets.lastIndex(where: { $0.logged != nil && !$0.warmup }), let l = exercises[ex].sets[k].logged else { return }
    let drop = PlannedSet(warmup: false, drop: true, weight: grid.dropped(l.weight), reps: l.reps, repMin: nil, repMax: nil, rir: 0, logged: nil, skipped: false)
    exercises[ex].sets.insert(drop, at: k + 1)
    // History positions after the insert point shift by one.
    order = order.map { $0.ex == ex && $0.set > k ? SetPosition(ex: ex, set: $0.set + 1) : $0 }
    cursor = SetPosition(ex: ex, set: k + 1)
    rest = nil
    loadDraft()
  }

  // MARK: moving around

  public mutating func goTo(exercise: Int) {
    guard exercises.indices.contains(exercise) else { return }
    if let s = exercises[exercise].sets.firstIndex(where: { $0.pending }) {
      cursor = SetPosition(ex: exercise, set: s)
    } else {
      cursor = SetPosition(ex: exercise, set: exercises[exercise].sets.count - 1)
    }
    loadDraft()
  }

  public mutating func nextExercise() { goTo(exercise: min(cursor.ex + 1, exercises.count - 1)) }
  public mutating func previousExercise() { goTo(exercise: max(cursor.ex - 1, 0)) }

  public mutating func clearRestIfOver(now: Date) -> Bool {
    guard let r = rest, r.endsAt <= now else { return false }
    rest = nil
    return true
  }
  public mutating func skipRest() { rest = nil }

  // MARK: moving on after a set

  /// Moves the cursor to the next set to do and returns the rest to take (seconds, 0 = none) and whether the exercise changed.
  private mutating func advance(from done: SetPosition) -> (Int, Bool) {
    let ex = exercises[done.ex]
    let justLogged = ex.sets[done.set]
    var restSeconds = 0
    if justLogged.drop { restSeconds = 0 } else if justLogged.warmup { restSeconds = 30 } else { restSeconds = ex.spec.rest }

    // Warm-ups and drops stay in their exercise.
    if justLogged.warmup || justLogged.drop, let s = firstPending(in: done.ex, after: done.set) {
      cursor = SetPosition(ex: done.ex, set: s)
      loadDraft()
      return (restSeconds, false)
    }

    // Superset: alternate with the next member that still has working sets; the rest comes after the last member of the round.
    if let g = ex.spec.superset {
      let members = exercises.indices.filter { exercises[$0].spec.superset == g }
      if members.count > 1, let pos = members.firstIndex(of: done.ex) {
        for step in 1..<members.count {
          let mi = members[(pos + step) % members.count]
          if let s = firstPending(in: mi) {
            let wrapped = (pos + step) >= members.count
            cursor = SetPosition(ex: mi, set: s)
            loadDraft()
            return (wrapped ? restSeconds : 0, true)
          }
        }
      }
    }

    if let s = firstPending(in: done.ex, after: done.set) ?? firstPending(in: done.ex) {
      cursor = SetPosition(ex: done.ex, set: s)
      loadDraft()
      return (restSeconds, false)
    }
    for i in (done.ex + 1)..<max(done.ex + 1, exercises.count) {
      if let s = firstPending(in: i) {
        cursor = SetPosition(ex: i, set: s)
        loadDraft()
        return (restSeconds, true)
      }
    }
    if let p = firstPending() {
      cursor = p
      loadDraft()
      return (restSeconds, true)
    }
    // Everything is done: the cursor stays on the last set.
    return (0, false)
  }

  private func firstPending(in ex: Int, after set: Int = -1) -> Int? {
    exercises[ex].sets.indices.first { $0 > set && exercises[ex].sets[$0].pending }
  }

  private func firstPending() -> SetPosition? {
    for i in exercises.indices { if let s = firstPending(in: i) { return SetPosition(ex: i, set: s) } }
    return nil
  }
}
