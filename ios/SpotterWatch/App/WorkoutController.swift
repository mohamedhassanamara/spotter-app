import Combine
import HealthKit
import SwiftUI
import WatchConnectivity
#if canImport(WatchCore)
import WatchCore
#endif
import WatchKit

enum WorkoutStage: Equatable { case idle, starting, running, paused, ending, summary }

struct WorkoutSummary: Equatable {
  var title: String
  var duration: Int
  var sets: Int
  var volume: Double
  var avgHr: Double?
  var kcal: Double?
  var saved: Bool
}

/// The Watch's strength workout: an HKWorkoutSession (Traditional Strength Training, indoor) with a live builder for heart rate and active
/// energy, the logging state (`StrengthSession`, written to disk after every change), and the link to the phone.
///
/// Rules this class keeps:
///  - Every way of ending (End, Discard, the system ending the session, a failure, recovery after a crash) goes through `finalize()`:
///    the session ends, the builder finishes, the mirror closes, the state on disk is cleared, exactly once.
///  - The phone is optional: mirroring is tried at the start and again whenever it is lost; the Watch keeps recording without it, and
///    resends the full state when the phone is back.
///  - Exactly one workout is saved to Health, by the Watch. The phone only records the sets.
@MainActor
final class WorkoutController: NSObject, ObservableObject {
  static let shared = WorkoutController()

  @Published private(set) var stage: WorkoutStage = .idle
  @Published private(set) var session: StrengthSession?
  @Published private(set) var elapsed = 0
  @Published private(set) var heartRate: Double?
  @Published private(set) var avgHeartRate: Double?
  @Published private(set) var kcal: Double = 0
  @Published private(set) var summary: WorkoutSummary?
  @Published private(set) var mirrorConnected = false
  @Published private(set) var restOver = false

  private let store = HKHealthStore()
  private var hk: HKWorkoutSession?
  private var builder: HKLiveWorkoutBuilder?
  private var ticker: Timer?
  private var endRequested = false
  private var saveOnEnd = true
  private var finalized = false
  private var liveSeq = 0
  private var lastLiveAt = Date.distantPast
  private var liveDirty = true
  private var lastMirrorTry = Date.distantPast

  private let hrType = HKQuantityType(.heartRate)
  private let energyType = HKQuantityType(.activeEnergyBurned)

  private override init() {
    super.init()
    PhoneLink.shared.onReachable = { [weak self] in Task { @MainActor in self?.phoneBack() } }
  }

  var haptics: Bool { PhoneLink.shared.snapshot?.settings.haptics ?? true }
  private func play(_ t: WKHapticType) { if haptics { WKInterfaceDevice.current().play(t) } }

  // MARK: starting

  func start(routine: RoutineSpec) async {
    guard stage == .idle || stage == .summary else { return }
    summary = nil
    stage = .starting
    finalized = false
    endRequested = false
    saveOnEnd = true
    liveSeq = 0
    heartRate = nil
    avgHeartRate = nil
    kcal = 0
    elapsed = 0
    let s = StrengthSession(routine: routine, now: Date())
    session = s
    persist()
    let config = HKWorkoutConfiguration()
    config.activityType = .traditionalStrengthTraining
    config.locationType = .indoor
    do {
      try await requestAuthorization()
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
      stage = .running
      startTicker()
      play(.start)
      await tryMirror()
      pushLive(force: true)
    } catch {
      // Health said no (or failed): the workout can still be logged and sent; it just is not saved to Health.
      hk = nil
      builder = nil
      stage = .running
      startTicker()
      pushLive(force: true)
    }
  }

  private func requestAuthorization() async throws {
    let read: Set<HKObjectType> = [HKObjectType.workoutType(), hrType, energyType]
    let share: Set<HKSampleType> = [HKObjectType.workoutType(), energyType, hrType]
    try await store.requestAuthorization(toShare: share, read: read)
  }

  // MARK: recovery (the app was killed or crashed mid-workout)

  func recoverIfNeeded() async {
    guard stage == .idle else { return }
    // A cardio session in progress is the cardio controller's to recover.
    if Disk.read(Disk.activeCardio) != nil { return }
    let saved = Disk.load(StrengthSession.self, Disk.active)
    let recovered = try? await store.recoverActiveWorkoutSession()
    switch (saved, recovered) {
    case let (saved?, recovered?):
      session = saved
      hk = recovered
      let b = recovered.associatedWorkoutBuilder()
      b.delegate = self
      recovered.delegate = self
      builder = b
      finalized = false
      endRequested = false
      liveSeq = 0
      stage = recovered.state == .paused ? .paused : .running
      startTicker()
      await tryMirror()
      pushLive(force: true)
    case let (saved?, nil):
      // The system already ended the workout session: what was logged is still sent to the phone.
      session = saved
      await finalizeWithoutHealth()
    case let (nil, recovered?):
      // A workout session with no log of ours: end it and drop it, so the Watch does not stay in workout mode.
      recovered.delegate = self
      hk = recovered
      builder = recovered.associatedWorkoutBuilder()
      saveOnEnd = false
      endRequested = true
      recovered.end()
    case (nil, nil):
      break
    }
  }

  // MARK: logging (every change is written to disk and offered to the phone)

  func mutate(_ change: (inout StrengthSession) -> Void) {
    guard var s = session else { return }
    change(&s)
    session = s
    persist()
    liveDirty = true
    pushLive()
  }

  func complete() {
    var done = false
    mutate { done = $0.complete(now: Date()) != nil }
    if done { play(.success) }
  }

  func undo() {
    var ok = false
    mutate { ok = $0.undoLast() }
    if ok { play(.retry) }
  }

  private func persist() {
    if let s = session { Disk.save(s, Disk.active) }
  }

  // MARK: pause / end

  func pause() { guard stage == .running else { return }; hk?.pause(); if hk == nil { stage = .paused } }
  func resume() { guard stage == .paused else { return }; hk?.resume(); if hk == nil { stage = .running } }

  /// End from the Watch. [save] false = discard.
  func end(save: Bool) {
    guard !endRequested, stage == .running || stage == .paused || stage == .starting else { return }
    endRequested = true
    saveOnEnd = save
    stage = .ending
    if let hk, hk.state != .ended { hk.end() } else { Task { await finalize() } }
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
    guard stage == .running || stage == .paused, var s = session else { return }
    elapsed = builder.map { Int($0.elapsedTime) } ?? Int(Date().timeIntervalSince(s.startedAt))
    if s.clearRestIfOver(now: Date()) {
      session = s
      persist()
      play(.directionUp) // the rest is over: go
      liveDirty = true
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
      liveDirty = true
    } catch {
      mirrorConnected = false
    }
  }

  private func phoneBack() {
    guard stage == .running || stage == .paused else { return }
    Task {
      await tryMirror()
      pushLive(force: true)
    }
  }

  /// Sends the complete state: through the mirrored session when there is one, over WatchConnectivity otherwise. At most once a second, and
  /// at least every 5 s for the heart rate.
  private func pushLive(force: Bool = false, phase: String? = nil) {
    guard let s = session else { return }
    let now = Date()
    if !force && !liveDirty && now.timeIntervalSince(lastLiveAt) < 5 { return }
    if !force && now.timeIntervalSince(lastLiveAt) < 1 { return }
    lastLiveAt = now
    liveDirty = false
    liveSeq += 1
    let p = phase ?? (stage == .paused ? "paused" : "running")
    let json = Wire.liveJSON(s, phase: p, elapsed: elapsed, hr: heartRate, seq: liveSeq, now: now)
    if mirrorConnected, let hk, let data = json.data(using: .utf8) {
      Task { try? await hk.sendToRemoteWorkoutSession(data: data) }
    } else {
      PhoneLink.shared.sendLive(json)
    }
  }

  // MARK: finishing

  /// The one place a workout ends: the builder finishes (saving to Health once, or discarding), the result goes to the phone, state is cleared.
  private func finalize() async {
    guard !finalized else { return }
    guard let s = session else {
      // A Health workout with no log of ours (recovery found it): closed and dropped, so the Watch leaves workout mode.
      finalized = true
      if let builder {
        try? await builder.endCollection(at: Date())
        builder.discardWorkout()
      }
      hk = nil
      builder = nil
      stage = .idle
      return
    }
    finalized = true
    ticker?.invalidate()
    ticker = nil
    let end = Date()
    var hkUuid: String?
    let avg = avgHeartRate
    var maxHr: Double?
    var kcalTotal: Double? = kcal > 0 ? kcal : nil
    var saved = false
    if let builder {
      do {
        try await builder.endCollection(at: end)
        if let st = builder.statistics(for: hrType) { maxHr = st.maximumQuantity()?.doubleValue(for: .count().unitDivided(by: .minute())) }
        if let st = builder.statistics(for: energyType) { kcalTotal = st.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? kcalTotal }
        if saveOnEnd {
          let w = try await builder.finishWorkout()
          hkUuid = w?.uuid.uuidString
          saved = w != nil
        } else {
          builder.discardWorkout()
        }
      } catch {
        // The save failed: the sets are still sent (without a Health link) and the summary says it was not saved.
        saved = false
      }
    }
    if saveOnEnd {
      pushLive(force: true, phase: "saved")
      PhoneLink.shared.send(id: s.uuid, json: Wire.resultJSON(s, endedAt: end, hkWorkoutUuid: hkUuid, avgHr: avg, maxHr: maxHr, activeKcal: kcalTotal))
      PhoneLink.shared.advanceNext(after: s.routineId, now: end)
    } else {
      pushLive(force: true, phase: "discarded")
      PhoneLink.shared.send(id: s.uuid, json: Wire.discardedJSON(uuid: s.uuid))
    }
    Disk.remove(Disk.active)
    summary = WorkoutSummary(title: s.routineName, duration: Int(end.timeIntervalSince(s.startedAt)), sets: s.workingSetCount, volume: s.volume, avgHr: avg, kcal: kcalTotal, saved: saved)
    hk = nil
    builder = nil
    mirrorConnected = false
    stage = saveOnEnd ? .summary : .idle
    if !saveOnEnd { session = nil; summary = nil }
  }

  /// Recovery when the system had already ended the Health workout: nothing to finish there, but the log still goes to the phone.
  private func finalizeWithoutHealth() async {
    guard let s = session else { return }
    finalized = true
    let end = s.loggedSets.last?.at ?? Date()
    if s.workingSetCount > 0 {
      PhoneLink.shared.send(id: s.uuid, json: Wire.resultJSON(s, endedAt: end, hkWorkoutUuid: nil, avgHr: nil, maxHr: nil, activeKcal: nil))
      PhoneLink.shared.advanceNext(after: s.routineId, now: end)
    }
    Disk.remove(Disk.active)
    session = nil
    stage = .idle
  }
}

// MARK: - HKWorkoutSessionDelegate

extension WorkoutController: HKWorkoutSessionDelegate {
  nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
    Task { @MainActor in
      switch toState {
      case .paused:
        if self.stage == .running { self.stage = .paused; self.liveDirty = true; self.pushLive(force: true) }
      case .running:
        if self.stage == .paused || self.stage == .starting { self.stage = .running; self.liveDirty = true; self.pushLive(force: true) }
      case .ended:
        // Whatever ended it (End here, the system, a failure): saved once, below.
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
    // The phone went away: the Watch keeps recording and tries the mirror again (every 20 s, and when the phone is reachable).
    Task { @MainActor in self.mirrorConnected = false }
  }
}

// MARK: - HKLiveWorkoutBuilderDelegate

extension WorkoutController: HKLiveWorkoutBuilderDelegate {
  nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

  nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
    let bpm = HKUnit.count().unitDivided(by: .minute())
    var hr: Double?, avg: Double?, kcal: Double?
    if collectedTypes.contains(HKQuantityType(.heartRate)), let st = workoutBuilder.statistics(for: HKQuantityType(.heartRate)) {
      hr = st.mostRecentQuantity()?.doubleValue(for: bpm)
      avg = st.averageQuantity()?.doubleValue(for: bpm)
    }
    if collectedTypes.contains(HKQuantityType(.activeEnergyBurned)), let st = workoutBuilder.statistics(for: HKQuantityType(.activeEnergyBurned)) {
      kcal = st.sumQuantity()?.doubleValue(for: .kilocalorie())
    }
    Task { @MainActor in
      if let hr { self.heartRate = hr }
      if let avg { self.avgHeartRate = avg }
      if let kcal { self.kcal = kcal }
    }
  }
}
