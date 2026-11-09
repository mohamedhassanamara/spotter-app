import Combine
import HealthKit
import SwiftUI
#if canImport(WatchCore)
import WatchCore
#endif
import WatchKit

enum CardioStage: Equatable { case idle, starting, running, paused, ending, rating, summary }

struct CardioSummary: Equatable {
  var title: String
  var seconds: Int
  var avgHr: Double?
  var maxHr: Double?
  var inZonePct: Double?
  var saved: Bool
  var rating: String?
}

/// A cardio session on the Watch: an HKWorkoutSession with the right activity type for the machine, and our own step engine (`CardioSession`)
/// running the plan: step changes, heads-ups and heart-rate alerts as haptics, the machine level, skip, pause. Same rules as the strength
/// workout: every end goes through `finalize()` (session ended, builder finished once, state on disk cleared), the phone is optional (mirrored
/// when reachable, retried when lost), and exactly one workout is saved to Health, by the Watch.
@MainActor
final class CardioController: NSObject, ObservableObject {
  static let shared = CardioController()

  @Published private(set) var stage: CardioStage = .idle
  @Published private(set) var session: CardioSession?
  @Published private(set) var active = 0
  @Published private(set) var heartRate: Double?
  @Published private(set) var kcal: Double = 0
  @Published private(set) var summary: CardioSummary?
  @Published private(set) var mirrorConnected = false
  @Published private(set) var zoneStatus: String = "none" // none | in | high | low

  private let store = HKHealthStore()
  private var hk: HKWorkoutSession?
  private var builder: HKLiveWorkoutBuilder?
  private var ticker: Timer?
  private var alerts = ZoneAlertEngine()
  private var lastActive = 0
  private var endRequested = false
  private var saveOnEnd = true
  private var finalized = false
  private var liveSeq = 0
  private var lastLiveAt = Date.distantPast
  private var lastMirrorTry = Date.distantPast
  private var samples: [(at: Date, bpm: Double)] = []
  private var hkUuid: String?
  private var pending: PendingCardio?

  private let hrType = HKQuantityType(.heartRate)
  private let energyType = HKQuantityType(.activeEnergyBurned)

  private override init() {
    super.init()
    PhoneLink.shared.onReachable = { [weak self] in Task { @MainActor in self?.phoneBack() } }
  }

  private var haptics: Bool { PhoneLink.shared.snapshot?.settings.haptics ?? true }
  private func play(_ t: WKHapticType) { if haptics { WKInterfaceDevice.current().play(t) } }

  static func configuration(for modality: String) -> HKWorkoutConfiguration {
    let c = HKWorkoutConfiguration()
    switch modality {
    case "outdoorRun": c.activityType = .running; c.locationType = .outdoor
    case "treadmill": c.activityType = .running; c.locationType = .indoor
    case "bike": c.activityType = .cycling; c.locationType = .indoor
    case "stairMachine": c.activityType = .stairClimbing; c.locationType = .indoor
    case "elliptical": c.activityType = .elliptical; c.locationType = .indoor
    default: c.activityType = .mixedCardio; c.locationType = .indoor
    }
    return c
  }

  // MARK: start

  func start(spec: CardioSessionSpec, variant: VariantSpec, modality: String, zones: [ZoneSpec]) async {
    guard stage == .idle || stage == .summary else { return }
    summary = nil
    stage = .starting
    finalized = false
    endRequested = false
    saveOnEnd = true
    liveSeq = 0
    heartRate = nil
    kcal = 0
    active = 0
    lastActive = -1
    samples = []
    hkUuid = nil
    alerts = ZoneAlertEngine()
    let s = CardioSession(session: spec, variant: variant, modality: modality, zones: zones, now: Date())
    session = s
    Disk.save(s, Disk.activeCardio)
    let config = Self.configuration(for: modality)
    do {
      let read: Set<HKObjectType> = [HKObjectType.workoutType(), hrType, energyType]
      let share: Set<HKSampleType> = [HKObjectType.workoutType(), energyType, hrType]
      try await store.requestAuthorization(toShare: share, read: read)
      let hk = try HKWorkoutSession(healthStore: store, configuration: config)
      let builder = hk.associatedWorkoutBuilder()
      builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: config)
      hk.delegate = self
      builder.delegate = self
      self.hk = hk
      self.builder = builder
      let now = Date()
      hk.startActivity(with: now)
      try await builder.beginCollection(at: now)
    } catch {
      // Health said no: the session still runs on the timer, it is just not saved to Health.
      hk = nil
      builder = nil
    }
    stage = .running
    startTicker()
    play(.start)
    await tryMirror()
    pushLive(force: true)
  }

  // MARK: recovery

  func recoverIfNeeded() async {
    guard stage == .idle else { return }
    if let p = Disk.load(PendingCardio.self, Disk.pendingCardio) {
      // Killed at the rating screen: the session still goes to the phone, unrated.
      PhoneLink.shared.send(id: p.uuid, json: p.json)
      PhoneLink.shared.markCardio(key: p.key, status: "done")
      Disk.remove(Disk.pendingCardio)
    }
    guard let saved = Disk.load(CardioSession.self, Disk.activeCardio) else { return }
    let recovered = try? await store.recoverActiveWorkoutSession()
    session = saved
    if let recovered {
      hk = recovered
      let b = recovered.associatedWorkoutBuilder()
      b.delegate = self
      recovered.delegate = self
      builder = b
      finalized = false
      endRequested = false
      liveSeq = 0
      lastActive = -1
      stage = recovered.state == .paused ? .paused : .running
      startTicker()
      await tryMirror()
      pushLive(force: true)
    } else {
      // The system already ended the workout: what was done is sent to the phone.
      finalized = true
      let end = Date()
      PhoneLink.shared.send(id: saved.uuid, json: Wire.cardioResultJSON(saved, endedAt: end, elapsed: min(saved.totalSeconds, Int(end.timeIntervalSince(saved.startedAt))), hkWorkoutUuid: nil, rating: nil, hr: []))
      PhoneLink.shared.markCardio(key: saved.key, status: "done")
      Disk.remove(Disk.activeCardio)
      session = nil
      stage = .idle
    }
  }

  // MARK: controls

  func pause() { guard stage == .running else { return }; hk?.pause(); if hk == nil { stage = .paused } }
  func resume() { guard stage == .paused else { return }; hk?.resume(); if hk == nil { stage = .running } }

  func skipStep() {
    guard var s = session, stage == .running || stage == .paused else { return }
    if s.skipStep(active: active) > 0 {
      session = s
      Disk.save(s, Disk.activeCardio)
      play(.click)
      pushLive(force: true)
    }
  }

  func adjustLevel(by d: Double) {
    guard var s = session else { return }
    s.setLevel(max(0, (s.level ?? 5) + d), active: active)
    session = s
    Disk.save(s, Disk.activeCardio)
    play(.click)
  }

  func end(save: Bool) {
    guard !endRequested, stage == .running || stage == .paused || stage == .starting else { return }
    endRequested = true
    saveOnEnd = save
    stage = .ending
    if let hk, hk.state != .ended { hk.end() } else { Task { await finalize() } }
  }

  /// The rating from the emoji picker (or nil: skipped): the result goes to the phone.
  func rate(_ rating: String?) {
    guard stage == .rating, let p = pending, let s = session else { return }
    var json = p.json
    if let rating, var obj = (try? JSONSerialization.jsonObject(with: Data(p.json.utf8))) as? [String: Any] {
      obj["rating"] = rating
      json = Wire.encode(obj)
    }
    PhoneLink.shared.send(id: p.uuid, json: json)
    PhoneLink.shared.markCardio(key: p.key, status: "done")
    Disk.remove(Disk.pendingCardio)
    pending = nil
    var sum = summary
    sum?.rating = rating
    summary = sum
    _ = s
    stage = .summary
  }

  func dismissSummary() {
    guard stage == .summary else { return }
    stage = .idle
    summary = nil
    session = nil
  }

  // MARK: ticking

  private func startTicker() {
    ticker?.invalidate()
    ticker = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in Task { @MainActor in self?.tick() } }
  }

  private func tick() {
    guard stage == .running || stage == .paused, let s = session else { return }
    let a = builder.map { Int($0.elapsedTime) } ?? Int(Date().timeIntervalSince(s.startedAt))
    active = a
    if stage == .running {
      for e in s.events(from: lastActive, to: a) {
        switch e {
        case .stepStart(_, let feel):
          switch feel { case .push: play(.directionUp); case .ease: play(.directionDown); case .neutral: play(.notification) }
        case .headsUp: play(.click)
        case .finished: play(.stop)
        default: break
        }
      }
      lastActive = a
      let p = s.position(active: a)
      if !p.finished, let e = alerts.evaluate(stepIndex: p.index, low: p.step.low, high: p.step.high, bpm: heartRate, now: ProcessInfo.processInfo.systemUptime) {
        switch e {
        case .zoneHigh: play(.failure)
        case .zoneLow: play(.retry)
        case .backInRange: play(.success)
        default: break
        }
      }
      if let hr = heartRate, let lo = p.step.low, let hi = p.step.high { zoneStatus = hr > Double(hi) ? "high" : (hr < Double(lo) ? "low" : "in") } else { zoneStatus = "none" }
    }
    if !mirrorConnected, Date().timeIntervalSince(lastMirrorTry) > 20 { Task { await tryMirror() } }
    pushLive()
  }

  // MARK: the phone

  private func tryMirror() async {
    lastMirrorTry = Date()
    guard let hk, hk.state == .running || hk.state == .paused else { return }
    do {
      try await hk.startMirroringToCompanionDevice()
      mirrorConnected = true
    } catch { mirrorConnected = false }
  }

  private func phoneBack() {
    guard stage == .running || stage == .paused else { return }
    Task { await tryMirror(); pushLive(force: true) }
  }

  private func pushLive(force: Bool = false, phase: String? = nil) {
    guard let s = session else { return }
    let now = Date()
    if !force && now.timeIntervalSince(lastLiveAt) < 1 { return }
    lastLiveAt = now
    liveSeq += 1
    let json = Wire.cardioLiveJSON(s, phase: phase ?? (stage == .paused ? "paused" : "running"), active: active, hr: heartRate, seq: liveSeq)
    if mirrorConnected, let hk, let data = json.data(using: .utf8) {
      Task { try? await hk.sendToRemoteWorkoutSession(data: data) }
    } else {
      PhoneLink.shared.sendLive(json)
    }
  }

  // MARK: finishing

  private func finalize() async {
    guard !finalized else { return }
    guard let s = session else {
      finalized = true
      if let builder { try? await builder.endCollection(at: Date()); builder.discardWorkout() }
      hk = nil; builder = nil; stage = .idle
      return
    }
    finalized = true
    ticker?.invalidate()
    ticker = nil
    let end = Date()
    var saved = false
    var maxHr: Double?
    if let builder {
      do {
        try await builder.endCollection(at: end)
        maxHr = builder.statistics(for: hrType)?.maximumQuantity()?.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        if saveOnEnd {
          let w = try await builder.finishWorkout()
          hkUuid = w?.uuid.uuidString
          saved = w != nil
        } else { builder.discardWorkout() }
      } catch { saved = false }
    }
    let elapsed = min(s.totalSeconds + s.skippedSeconds, max(active, Int(end.timeIntervalSince(s.startedAt))))
    pushLive(force: true, phase: saveOnEnd ? "saved" : "discarded")
    Disk.remove(Disk.activeCardio)
    hk = nil; builder = nil; mirrorConnected = false
    guard saveOnEnd else {
      PhoneLink.shared.send(id: s.uuid, json: Wire.cardioDiscardedJSON(uuid: s.uuid))
      session = nil
      stage = .idle
      return
    }
    let avg = samples.isEmpty ? nil : samples.map { $0.bpm }.reduce(0, +) / Double(samples.count)
    let json = Wire.cardioResultJSON(s, endedAt: end, elapsed: min(active, s.totalSeconds), hkWorkoutUuid: hkUuid, rating: nil, hr: samples)
    pending = PendingCardio(uuid: s.uuid, key: s.key, json: json)
    Disk.save(pending, Disk.pendingCardio)
    let pct = CardioStats.timeInZonePct(samples: samples.map { (sec: Int($0.at.timeIntervalSince(s.startedAt)), bpm: $0.bpm) }) { sec in
      let p = s.position(active: max(0, sec))
      return p.step
    }
    summary = CardioSummary(title: s.title, seconds: elapsed, avgHr: avg, maxHr: maxHr, inZonePct: pct, saved: saved, rating: nil)
    stage = .rating
  }
}

extension CardioController: HKWorkoutSessionDelegate {
  nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
    Task { @MainActor in
      switch toState {
      case .paused: if self.stage == .running { self.stage = .paused; self.pushLive(force: true) }
      case .running: if self.stage == .paused || self.stage == .starting { self.stage = .running; self.pushLive(force: true) }
      case .ended:
        if !self.endRequested { self.endRequested = true; self.saveOnEnd = true }
        self.stage = .ending
        await self.finalize()
      default: break
      }
    }
  }

  nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
    Task { @MainActor in if !self.endRequested { self.end(save: true) } }
  }

  nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didDisconnectFromRemoteDeviceWithError error: Error?) {
    Task { @MainActor in self.mirrorConnected = false }
  }
}

extension CardioController: HKLiveWorkoutBuilderDelegate {
  nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

  nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
    let bpm = HKUnit.count().unitDivided(by: .minute())
    var hr: Double?, kcal: Double?
    if collectedTypes.contains(HKQuantityType(.heartRate)) { hr = workoutBuilder.statistics(for: HKQuantityType(.heartRate))?.mostRecentQuantity()?.doubleValue(for: bpm) }
    if collectedTypes.contains(HKQuantityType(.activeEnergyBurned)) { kcal = workoutBuilder.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie()) }
    Task { @MainActor in
      if let hr { self.heartRate = hr; self.samples.append((at: Date(), bpm: hr)) }
      if let kcal { self.kcal = kcal }
    }
  }
}
