import Foundation
import Observation
import SwiftUI
import WatchKit
import WidgetKit

/// The workout being recorded here, kept on disk so nothing is lost when the app is closed.
struct Tracked: Codable {
  var session: WatchSession
  var heart = HeartLog()
  var kcal = 0.0
  /// Of a cardio session.
  var metres: Double?
  var log: RunLog?
  var coach: RunCoach?
  /// Since when the iPhone has said nothing about it.
  var missingSince: Date?
}

/// A finished workout, for the closing screen.
struct Finished: Equatable {
  var session: WatchSession
  var end: Date
  var heart: HeartLog
  var kcal: Double
  var metres: Double?
  /// Nil while Health is saving; false when it could not.
  var saved: Bool?
  var recorded: Bool
}

/// The numbers being set for the next set.
struct Draft: Equatable {
  var key: String
  var weight: Double
  var reps: Int
  var effort: Int?
}

/// Everything the Watch app shows and does. What the workout looks like is decided in Core/Deck.swift.
@MainActor @Observable
final class WatchModel {
  static let shared = WatchModel()

  private(set) var deck = Deck()
  private(set) var session: WatchSession?
  private(set) var tracked: Tracked?
  private(set) var recording = Recorder.State.idle
  private(set) var isResting = false
  private(set) var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
  private(set) var reachable = false
  var finished: Finished?
  var draft: Draft?
  /// The set chosen by hand, instead of the next one.
  private(set) var picked: String?
  /// What the Watch just tapped for, in words.
  private(set) var said: String?

  @ObservationIgnored private let link = PhoneLink()
  @ObservationIgnored private let recorder = Recorder()
  @ObservationIgnored private var mayRecord = false
  @ObservationIgnored private var refused: String?
  @ObservationIgnored private var closing = false
  /// The app was closed in a workout: its recording may still be running and is taken up again.
  @ObservationIgnored private var restored = false
  @ObservationIgnored private var launched = false
  @ObservationIgnored private var loop: Task<Void, Never>?
  @ObservationIgnored private var editing: Task<Void, Never>?
  @ObservationIgnored private var beatAt = Date.distantPast
  @ObservationIgnored private var beatOf: Double?
  @ObservationIgnored private var savedAt = Date.distantPast
  @ObservationIgnored private var sentAt = Date.distantPast
  @ObservationIgnored private var pauseAsked = Date.distantPast
  @ObservationIgnored private var saidUntil = Date.distantPast
  @ObservationIgnored private var rung: Double?
  @ObservationIgnored private var complication: SpotterWidgetData?

  var saver: BatterySaver { BatterySaver(wanted: deck.saver, lowPower: lowPower, inWorkout: session != nil) }
  var look: Look { Look(deck.live.palette) }
  /// A cardio session has the zones of its machine.
  private var bounds: [Int] { tracked?.session.run?.bounds ?? deck.live.zones }
  var zone: Int? { tracked?.heart.latest.flatMap { HeartLog.zone($0, bounds) } }

  // MARK: life

  func launch() {
    guard !launched else { return }
    launched = true
    deck = Disk.read("deck.json") ?? Deck()
    tracked = Disk.read("tracked.json")
    restored = tracked != nil
    link.onLive = { [weak self] in self?.take($0) }
    link.onPlan = { [weak self] in
      self?.deck.receive($0)
      self?.changed()
    }
    link.onReachable = { [weak self] on in
      guard let self else { return }
      self.reachable = on
      if on {
        self.link.hello()
        self.push()
      }
    }
    recorder.onState = { [weak self] in self?.recorderIs($0) }
    recorder.onHeart = { [weak self] bpm, at in
      guard let self else { return }
      if let run = self.session?.run {
        guard !run.isPaused else { return }
        self.tracked?.log?.add(bpm, at: at, run: run)
      }
      let zones = self.bounds // Read first: it looks at `tracked`, which the next line is changing.
      self.tracked?.heart.add(bpm, at: at, zones: zones)
      self.beat()
    }
    recorder.onDistance = { [weak self] m in if self?.tracked?.session.run != nil { self?.tracked?.metres = m } }
    recorder.onEnergy = { [weak self] in self?.tracked?.kcal = $0 }
    NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
      MainActor.assumeIsolated { self?.lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled }
    }
    link.start()
    changed()
  }

  func opened() {
    launch()
    mayRecord = true
    link.hello()
    changed()
  }

  func openedByPhone() {
    launch()
    mayRecord = true
    refused = nil
    changed()
  }

  func recover() {
    launch()
    mayRecord = true
    Task {
      _ = await recorder.recover()
      changed()
    }
  }

  private func take(_ state: LiveState) {
    let resting = session?.restEnd
    guard deck.receive(state) else { return }
    changed()
    // The set was logged on the iPhone.
    if session?.restEnd != nil, resting == nil { rung = nil }
  }

  /// After every change: what is on screen, on disk, on the watch face, and whether a recording has to start or end.
  private func changed() {
    session = deck.session
    if let p = picked, let s = session?.position(of: p).map({ session!.exercises[$0.ex].sets[$0.set] }), !s.isDone {} else { picked = nil }
    if draft.map({ $0.key != currentKey }) ?? false { draft = nil }
    checkRest()
    if session?.run == nil { said = nil }
    Disk.write(deck, "deck.json")
    reconcile()
    followPause()
    updateComplication()
    if session != nil || tracked != nil { run() }
  }

  // MARK: a pause is the session's; the recording follows

  private func followPause() {
    guard let run = session?.run, recorder.isRecording, run.isPaused != (recorder.state == .paused) else { return }
    pauseAsked = Date()
    if run.isPaused { tracked?.log?.pause() }
    run.isPaused ? recorder.pause() : recorder.resume()
  }

  /// The system can pause a recording too: both side buttons at once.
  private func recorderIs(_ state: Recorder.State) {
    let before = recording
    recording = state
    guard let run = session?.run, before == .running && state == .paused || before == .paused && state == .running, run.isPaused != (state == .paused) else { return }
    // The answer to an older wish, overtaken by a newer one.
    if Date().timeIntervalSince(pauseAsked) < 5 { return followPause() }
    state == .paused ? deck.pauseRun() : deck.resumeRun()
    if state == .paused { tracked?.log?.pause() }
    push()
    changed()
  }

  // MARK: recording follows the workout

  private func reconcile() {
    guard !closing else { return }
    if var t = tracked {
      let id = t.session.id
      if let s = session, same(s, t.session) {
        t.session = s
        t.missingSince = nil
        tracked = t
        if recorder.state == .idle, mayRecord, refused != id { record(s) }
        return
      }
      if let e = deck.ending(of: t.session.sid ?? id) ?? t.session.client.flatMap({ deck.ending(of: $0) }) {
        let end = e.end.map { Date(timeIntervalSince1970: $0 / 1000) } ?? Date()
        close(save: e.finished, toHealth: e.rec ?? false, end: end, tell: true)
      } else if session != nil || t.missingSince.map({ Date().timeIntervalSince($0) > 60 }) ?? false {
        // The iPhone has moved on and never said how this one ended: what was recorded is kept.
        let end = t.session.run?.end(Date()) ?? lastSet(t.session) ?? Date()
        close(save: t.session.isWorthKeeping(end), toHealth: true, end: end, tell: true)
      } else if t.missingSince == nil {
        t.missingSince = Date()
        tracked = t
      }
      return
    }
    guard let s = session else { return }
    tracked = Tracked(session: s)
    if s.run != nil { tracked?.log = RunLog(); tracked?.coach = RunCoach() }
    finished = nil
    if mayRecord { record(s) }
  }

  private func same(_ a: WatchSession, _ b: WatchSession) -> Bool { a.isCalled(b.client) || a.isCalled(b.sid) }

  private func lastSet(_ s: WatchSession) -> Date? { s.sets.compactMap { $0.isDone ? $0.at : nil }.max().map { Date(timeIntervalSince1970: $0 / 1000) } }

  private func record(_ s: WatchSession) {
    let id = s.id
    Task {
      if restored {
        restored = false
        if await recorder.recover() { return changed() }
      }
      if await recorder.start(at: s.start, name: s.name, run: s.run) {
        guard let now = session, same(now, s) || now.id == id else { return changed() }
        deck.add(Command(op: .recording, sid: now.id))
        push()
        changed()
      } else if recorder.state == .idle {
        refused = id
      }
    }
  }

  /// Ends the recording. [toHealth]: this Watch saves the workout; otherwise the iPhone already has.
  private func close(save: Bool, toHealth: Bool, end: Date, tell: Bool) {
    guard let t = tracked else { return }
    closing = true
    let recorded = recorder.isRecording
    if save {
      finished = Finished(session: t.session, end: end, heart: t.heart, kcal: t.kcal, metres: t.metres, saved: recorded && toHealth ? nil : !toHealth, recorded: recorded)
      buzz(.success)
    }
    Task {
      var ok = false
      if save && toHealth && recorded {
        ok = await recorder.finish(at: end, segments: segments(t.session, end: end), effort: t.session.run.map { $0.effort(zoneSeconds: t.heart.zoneSeconds, end: end) } ?? t.session.effortScore)
      } else {
        recorder.discard()
      }
      if save, recorded || toHealth {
        var c = Command(op: .record, sid: t.session.id)
        c.saved = ok || !toHealth
        c.avg = t.heart.average.map { Int($0.rounded()) }
        c.max = t.heart.highest.map { Int($0.rounded()) }
        c.kcal = Int(t.kcal.rounded())
        // The graph covers what was measured, which is the whole workout unless recording began late.
        let from = t.session.run?.start ?? t.heart.first ?? t.session.start
        if let l = t.log, t.session.run != nil {
          c.metres = t.metres.map { Int($0.rounded()) }
          c.tgt = Int(l.target); c.in = Int(l.inRange); c.abv = Int(l.above)
        }
        c.secs = Int(end.timeIntervalSince(from))
        c.hr = t.heart.steps(from: from, to: end)
        c.zones = t.heart.zoneSeconds.map { Int($0) }
        deck.add(c)
        push()
      }
      if finished?.session.id == t.session.id, toHealth { finished?.saved = ok }
      tracked = nil
      Disk.remove("tracked.json")
      closing = false
      changed()
    }
  }

  /// From the first to the last set of each exercise in turn, as Health shows parts of a workout.
  private func segments(_ s: WatchSession, end: Date) -> [DateInterval] {
    let done = s.exercises.enumerated().flatMap { i, e in e.sets.compactMap { x in x.isDone ? x.at.map { (ex: i, at: Date(timeIntervalSince1970: $0 / 1000)) } : nil } }.sorted { $0.at < $1.at }
    var out: [DateInterval] = [], from = s.start
    for (i, d) in done.enumerated() where i == done.count - 1 || done[i + 1].ex != d.ex {
      if d.at > from, d.at <= end { out.append(DateInterval(start: from, end: d.at)) }
      from = max(from, d.at)
    }
    return out
  }

  // MARK: once a second while there is a workout

  private func run() {
    guard loop == nil else { return }
    loop = Task { [weak self] in
      while let self, self.session != nil || self.tracked != nil {
        self.tick()
        try? await Task.sleep(for: .seconds(1))
      }
      self?.loop = nil
    }
  }

  private func tick() {
    let now = Date()
    checkRest()
    coach(now)
    beat()
    if now.timeIntervalSince(savedAt) >= 30 {
      savedAt = now
      if let tracked { Disk.write(tracked, "tracked.json") }
      if tracked?.missingSince != nil { reconcile() }
    }
    if !deck.outbox.isEmpty, reachable, now.timeIntervalSince(sentAt) >= 15 { push() }
  }

  /// The heart rate of the moment, for the iPhone: with every reading in cardio, now and then while lifting.
  private func beat() {
    guard recorder.isRecording, reachable, let t = tracked else { return }
    let now = Date(), last = t.heart.samples.last?.t
    guard saver.beatDue(cardio: t.session.run != nil, since: now.timeIntervalSince(beatAt), fresh: last != beatOf) else { return }
    beatAt = now
    beatOf = last
    var b: [String: Any] = ["sid": t.session.id, "kcal": Int(t.kcal.rounded()), "zone": zone ?? 0]
    if let hr = t.heart.latest { b["hr"] = Int(hr.rounded()) }
    if let m = t.metres { b["m"] = Int(m) }
    link.beat(b)
  }

  /// What a cardio session taps for and says.
  private func coach(_ now: Date) {
    if said != nil, now >= saidUntil { said = nil }
    guard let run = session?.run, tracked?.coach != nil else { return }
    let bpm = tracked?.heart.latest, fresh = tracked?.heart.samples.last.map { now.timeIntervalSince1970 - $0.t < 15 } ?? false
    guard let cue = tracked?.coach?.hear(run, bpm: fresh ? bpm : nil, now: now) else { return }
    func say(_ text: String, _ h: WKHapticType) {
      said = text
      saidUntil = now.addingTimeInterval(6)
      buzz(h)
    }
    switch cue {
    case .tick: buzz(.click)
    case .step(let s): say("\(s.n) for \(Show.clock(s.s))", .notification)
    case .slower: say("Ease off a little", .directionDown)
    case .faster: say("Pick it up a little", .directionUp)
    case .done: say("All done", .success)
    }
  }

  private func checkRest() {
    let end = session?.restEnd, now = Date().timeIntervalSince1970 * 1000
    let on = end.map { $0 > now } ?? false
    if on != isResting { isResting = on }
    if let end, !on, rung != end {
      rung = end
      if now - end < 4000 { buzz(.notification) }
    }
  }

  private func push() {
    sentAt = Date()
    link.send(deck.outbox)
  }

  private func buzz(_ h: WKHapticType) { if deck.live.haptics { WKInterfaceDevice.current().play(h) } }

  // MARK: what the buttons do

  var currentKey: String? { picked ?? session?.nextKey }

  var current: (ex: Int, set: Int)? { currentKey.flatMap { session?.position(of: $0) } }

  /// The set after the current one.
  var following: (ex: Int, set: Int)? {
    guard let s = session, let p = current else { return nil }
    let key = s.exercises[p.ex].sets[p.set]
    guard let i = s.order.firstIndex(where: { key.matches($0) }) else { return nil }
    return s.order[(i + 1)...].lazy.compactMap { s.position(of: $0) }.first { !s.exercises[$0.ex].sets[$0.set].isDone }
  }

  var values: Draft? {
    guard let s = session, let p = current else { return nil }
    let set = s.exercises[p.ex].sets[p.set]
    return draft ?? Draft(key: currentKey ?? set.k, weight: set.w, reps: set.r, effort: set.e)
  }

  func change(_ f: (inout Draft, WatchExercise, WatchSet) -> Void) {
    guard var d = values, let s = session, let p = current else { return }
    let before = d
    f(&d, s.exercises[p.ex], s.exercises[p.ex].sets[p.set])
    guard d != before else { return }
    draft = d
    // The iPhone shows the new numbers too, once they have settled.
    editing?.cancel()
    editing = Task { [weak self] in
      try? await Task.sleep(for: .seconds(1.5))
      guard !Task.isCancelled, let self, let d = self.draft else { return }
      self.deck.edit(d.key, weight: d.weight, reps: d.reps, effort: d.effort)
      self.draft = nil
      self.push()
      self.changed()
    }
  }

  func pick(exercise: Int) {
    guard let s = session, let next = s.exercises[exercise].sets.first(where: { !$0.isDone }) else { return }
    picked = next.k
    draft = nil
    if isResting { skipRest() }
  }

  func start(_ r: Routine) {
    guard deck.start(r) != nil else { return }
    finished = nil
    mayRecord = true
    buzz(.start)
    push()
    changed()
  }

  /// The machine used last.
  var lastMachine: String? { UserDefaults.standard.string(forKey: "machine") }

  static func day(_ now: Date = Date()) -> String {
    let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: now)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
  }

  func start(_ plan: CardioPlan, _ o: RunOption, on m: Machine, key: String?) {
    guard deck.start(plan.run(o, on: m, key: key, now: Date())) != nil else { return }
    UserDefaults.standard.set(m.id, forKey: "machine")
    finished = nil
    mayRecord = true
    buzz(.start)
    push()
    changed()
  }

  func skipStep() {
    guard deck.skipStep() else { return }
    push()
    changed()
  }

  /// Logs the current set. False when it first has to be asked why (too heavy and short of the range, as on the iPhone).
  func log(why: String? = nil) -> Bool {
    guard let s = session, let p = current, let v = values else { return true }
    let set = s.exercises[p.ex].sets[p.set]
    if why == nil, !deck.live.reasons.isEmpty, set.needsReason(weight: v.weight, reps: v.reps) { return false }
    editing?.cancel()
    guard deck.log(set.k, weight: v.weight, reps: v.reps, effort: v.effort, why: why) else { return true }
    picked = nil
    draft = nil
    buzz(.success)
    push()
    changed()
    return true
  }

  /// The set logged last.
  var lastDone: WatchSet? { session?.sets.filter { $0.isDone }.max { ($0.at ?? 0) < ($1.at ?? 0) } }

  func correct(_ set: WatchSet, weight: Double, reps: Int, effort: Int?) {
    deck.edit(set.k, weight: weight, reps: reps, effort: effort)
    push()
    changed()
  }

  func undo() {
    guard let key = deck.undo() else { return }
    picked = key
    draft = nil
    buzz(.click)
    push()
    changed()
  }

  func addSet() {
    guard let s = session, let e = current?.ex ?? (s.exercises.isEmpty ? nil : s.exercises.count - 1), let key = deck.addSet(to: e) else { return }
    picked = key
    draft = nil
    buzz(.click)
    push()
    changed()
  }

  /// Last time's weights, or the lighter plan: the whole workout, or one exercise.
  func feelGood(_ full: Bool, exercise: Int? = nil) {
    deck.feelGood(full, exercise: exercise)
    draft = nil
    buzz(.click)
    push()
    changed()
  }

  func adjustRest(_ by: Int) {
    deck.adjustRest(by: by)
    buzz(.click)
    push()
    changed()
  }

  func skipRest() {
    rung = session?.restEnd
    deck.skipRest()
    push()
    changed()
  }

  func finish() {
    let now = Date()
    guard let s = session, s.isWorthKeeping(now) else { return discard() }
    let rec = recorder.isRecording
    tracked?.session = s
    closing = true
    deck.finish(recording: rec, now: now)
    push()
    changed()
    close(save: true, toHealth: rec, end: s.run?.end(now) ?? now, tell: true)
  }

  func discard() {
    guard session != nil else { return }
    closing = true
    deck.discard()
    push()
    changed()
    close(save: false, toHealth: false, end: Date(), tell: false)
    buzz(.stop)
  }

  func togglePause() {
    guard let run = session?.run else { return recording == .paused ? recorder.resume() : recorder.pause() }
    run.isPaused ? deck.resumeRun() : deck.pauseRun()
    buzz(run.isPaused ? .start : .stop)
    push()
    changed()
  }

  func setSaver(_ on: Bool) {
    deck.setSaver(on)
    push()
    changed()
  }

  // MARK: the watch face

  private func updateComplication() {
    var d = SpotterWidgetData()
    if let c = deck.live.palette { d.palette.accent = c.accent; d.palette.streak = c.streak; d.palette.warm = c.warm; d.palette.dark = c.dark }
    if let r = deck.plan?.ordered.first { d.next = .init(name: r.name, exercises: r.exercises.map { $0.n }, sets: r.setCount, minutes: r.minutes) }
    if let s = deck.plan?.streak { d.streak = .init(days: s.days, day: s.day, trained: s.trained, chance: s.chance, trainedDays: s.trainedDays) }
    if let s = session, let k = s.nextKey, let p = s.position(of: k) {
      d.active = .init(name: s.name, startedAt: s.startedAt ?? 0, done: s.doneCount, total: s.workingSets.count, exercise: s.exercises[p.ex].n, target: Show.target(s.exercises[p.ex].sets[p.set]))
    }
    guard d != complication, let url = SpotterWidgetData.folder?.appendingPathComponent(SpotterWidgetData.file), let data = try? JSONEncoder().encode(d) else { return }
    complication = d
    try? data.write(to: url, options: .atomic)
    WidgetCenter.shared.reloadAllTimelines()
  }
}

enum Disk {
  private static let folder: URL = {
    let f = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    try? FileManager.default.createDirectory(at: f, withIntermediateDirectories: true)
    return f
  }()

  static func read<T: Decodable>(_ name: String) -> T? {
    (try? Data(contentsOf: folder.appendingPathComponent(name))).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
  }

  static func write<T: Encodable>(_ value: T, _ name: String) {
    guard let data = try? JSONEncoder().encode(value) else { return }
    try? data.write(to: folder.appendingPathComponent(name), options: .atomic)
  }

  static func remove(_ name: String) { try? FileManager.default.removeItem(at: folder.appendingPathComponent(name)) }
}
