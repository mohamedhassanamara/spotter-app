import Combine
import HealthKit
import SwiftUI
import WatchKit

enum SessionStage: Equatable {
  case idle, starting, running, paused, ending, finished
}

/// The workout engine: one HKWorkoutSession + HKLiveWorkoutBuilder per session, mirrored to the phone so it sees the session and the heart
/// rate live. The Watch is the authority: it never stops because the phone goes away, and it saves the workout to Health exactly once.
@MainActor
final class WorkoutManager: NSObject, ObservableObject {
  static let shared = WorkoutManager()

  @Published private(set) var stage: SessionStage = .idle
  @Published private(set) var plan: SessionPlan?
  @Published private(set) var position: StepPosition?
  @Published private(set) var elapsed: Double = 0
  @Published private(set) var heartRate: Double?
  @Published private(set) var averageHeartRate: Double?
  @Published private(set) var zoneStatus: ZoneStatus = .none
  @Published private(set) var phoneReachable = false

  private let store = HKHealthStore()
  private var session: HKWorkoutSession?
  private var builder: HKLiveWorkoutBuilder?
  private var ticker: Timer?
  private var alerts = ZoneAlertEngine()
  private var lastPhase: WorkoutPhase = .running
  private var lastElapsedForHaptics: Double = 0
  private var hrAtMs: Double?
  private var seq = 0
  /// Saving happens once: whatever ends the session (End on the Watch, End on the phone, the plan running out), this flips first.
  private var finishRequested = false
  private var saveOnFinish = true
  private var sid: String { plan?.id ?? "unknown" }

  private override init() {
    super.init()
    PhoneLink.shared.onPlan = { [weak self] plan in Task { @MainActor in self?.adopt(plan: plan) } }
    PhoneLink.shared.onCommand = { [weak self] cmd in Task { @MainActor in await self?.handle(command: cmd) } }
    PhoneLink.shared.onReachability = { [weak self] r in
      Task { @MainActor in
        self?.phoneReachable = r
        if r, self?.stage == .running || self?.stage == .paused { await self?.reattachMirror(); self?.sendState() }
      }
    }
  }

  // MARK: starting

  /// The phone's Start: configuration from `startWatchApp(with:)`, plan from WatchConnectivity.
  func startFromPhone(configuration: HKWorkoutConfiguration) async {
    guard stage == .idle || stage == .finished else { return }
    phoneReachable = PhoneLink.shared.isReachable
    adopt(plan: PhoneLink.shared.latestPlan)
    await start(configuration: configuration)
  }

  private func adopt(plan new: SessionPlan?) {
    guard let new else { return }
    // A plan for a session that already ran (an old application context) must not replace the running one.
    if stage == .running || stage == .paused, let current = plan, current.id != new.id { return }
    plan = new
    refreshPosition()
  }

  static func configuration(for plan: SessionPlan) -> HKWorkoutConfiguration {
    let c = HKWorkoutConfiguration()
    switch plan.activity {
    case .running: c.activityType = .running
    case .cycling: c.activityType = .cycling
    case .elliptical: c.activityType = .elliptical
    case .stairs: c.activityType = .stairClimbing
    case .walking: c.activityType = .walking
    }
    c.locationType = plan.indoor ? .indoor : .outdoor
    return c
  }

  private func start(configuration: HKWorkoutConfiguration) async {
    stage = .starting
    finishRequested = false
    saveOnFinish = true
    alerts = ZoneAlertEngine()
    lastElapsedForHaptics = 0
    heartRate = nil
    averageHeartRate = nil
    hrAtMs = nil
    elapsed = 0
    seq = 0
    do {
      try await requestAuthorization()
      let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
      let builder = session.associatedWorkoutBuilder()
      builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
      session.delegate = self
      builder.delegate = self
      self.session = session
      self.builder = builder
      let startDate = Date()
      session.startActivity(with: startDate)
      try await builder.beginCollection(at: startDate)
      stage = .running
      startTicker()
      // The phone sees the session and the heart rate live through the mirrored session.
      try? await session.startMirroringToCompanionDevice()
      WKInterfaceDevice.current().play(.start)
      sendState()
    } catch {
      stage = .idle
      session = nil
      builder = nil
    }
  }

  private func requestAuthorization() async throws {
    var read: Set<HKObjectType> = [HKObjectType.workoutType()]
    for id in [HKQuantityTypeIdentifier.heartRate, .activeEnergyBurned, .distanceWalkingRunning, .distanceCycling] {
      if let t = HKQuantityType.quantityType(forIdentifier: id) { read.insert(t) }
    }
    var share: Set<HKSampleType> = [HKObjectType.workoutType()]
    for id in [HKQuantityTypeIdentifier.heartRate, .activeEnergyBurned, .distanceWalkingRunning, .distanceCycling] {
      if let t = HKQuantityType.quantityType(forIdentifier: id) { share.insert(t) }
    }
    try await store.requestAuthorization(toShare: share, read: read)
  }

  // MARK: recovery (the Watch app was relaunched mid-session)

  func recoverIfNeeded() async {
    guard stage == .idle, let recovered = try? await store.recoverActiveWorkoutSession() else { return }
    adopt(plan: PhoneLink.shared.latestPlan)
    let builder = recovered.associatedWorkoutBuilder()
    recovered.delegate = self
    builder.delegate = self
    session = recovered
    self.builder = builder
    finishRequested = false
    stage = recovered.state == .paused ? .paused : .running
    startTicker()
    await reattachMirror()
    sendState()
  }

  private func reattachMirror() async {
    guard let session, session.state == .running || session.state == .paused else { return }
    try? await session.startMirroringToCompanionDevice()
  }

  // MARK: ticking

  private func startTicker() {
    ticker?.invalidate()
    ticker = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in Task { @MainActor in self?.tick() } }
  }

  private func tick() {
    guard stage == .running || stage == .paused, let builder else { return }
    let e = builder.elapsedTime
    let before = lastElapsedForHaptics
    elapsed = e
    refreshPosition()
    if stage == .running, let plan {
      if !PlanStepper.stepStarts(plan, from: before, to: e).isEmpty { WKInterfaceDevice.current().play(.notification) }
      lastElapsedForHaptics = e
      if let p = position, !p.finished, let event = alerts.evaluate(stepIndex: p.index, step: p.step, bpm: heartRate, now: ProcessInfo.processInfo.systemUptime) {
        signal(event)
      }
      if position?.finished == true, plan.totalSeconds > 0 { WKInterfaceDevice.current().play(.stop) }
    }
    sendState()
  }

  private func refreshPosition() {
    guard let plan else { position = nil; return }
    position = PlanStepper.position(plan, elapsed: elapsed)
    if let p = position, let range = p.step.range, let hr = heartRate {
      zoneStatus = hr > range.upperBound ? .high : (hr < range.lowerBound ? .low : .inRange)
    } else {
      zoneStatus = .none
    }
  }

  private func signal(_ event: ZoneEvent) {
    let d = WKInterfaceDevice.current()
    switch event {
    case .tooHigh: d.play(.directionDown)
    case .tooLow: d.play(.directionUp)
    case .backInRange: d.play(.success)
    }
  }

  // MARK: phone → Watch

  func handle(command: PhoneCommand) async {
    switch command {
    case .pause: pause()
    case .resume: resume()
    case .end: end(save: true)
    case .discard: end(save: false)
    case .snapshot: sendState()
    case .mirror:
      await reattachMirror()
      sendState()
    }
  }

  // MARK: controls

  func pause() {
    guard stage == .running else { return }
    session?.pause()
  }

  func resume() {
    guard stage == .paused else { return }
    session?.resume()
  }

  /// End from the Watch or the phone: the session ends once, and is saved once (or discarded).
  func end(save: Bool) {
    guard !finishRequested, stage == .running || stage == .paused || stage == .starting else { return }
    finishRequested = true
    saveOnFinish = save
    stage = .ending
    session?.end()
  }

  /// Back to the idle screen after a finished session.
  func dismissSummary() {
    guard stage == .finished else { return }
    stage = .idle
    plan = nil
    position = nil
  }

  // MARK: Watch → phone

  private func currentPhase() -> WorkoutPhase {
    switch stage {
    case .paused: return .paused
    case .ending, .finished: return lastPhase
    default: return .running
    }
  }

  func sendState(phase: WorkoutPhase? = nil) {
    let p = phase ?? currentPhase()
    lastPhase = p
    seq += 1
    let state = WatchState(
      sid: sid, phase: p, elapsed: elapsed, stepIndex: position?.index ?? 0, hr: heartRate, hrAtMs: hrAtMs, avgHr: averageHeartRate,
      sentAtMs: Date().timeIntervalSince1970 * 1000, seq: seq)
    PhoneLink.shared.send(state)
    guard let session, let data = try? JSONEncoder().encode(state) else { return }
    Task { try? await session.sendToRemoteWorkoutSession(data: data) }
  }

  // MARK: finishing (the delegate calls this when the session has ended)

  private func finish() async {
    guard let builder else { return }
    let save = saveOnFinish
    do {
      try await builder.endCollection(at: Date())
      if save { _ = try await builder.finishWorkout() } else { builder.discardWorkout() }
    } catch {
      // A failed save is reported honestly: the phone is told it was not saved.
      sendState(phase: .discarded)
      cleanup()
      return
    }
    sendState(phase: save ? .saved : .discarded)
    cleanup()
  }

  private func cleanup() {
    ticker?.invalidate()
    ticker = nil
    session = nil
    builder = nil
    stage = .finished
  }
}

enum ZoneStatus { case none, inRange, high, low }

// MARK: - HKWorkoutSessionDelegate

extension WorkoutManager: HKWorkoutSessionDelegate {
  nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
    Task { @MainActor in
      switch toState {
      case .paused:
        self.stage = .paused
        self.sendState(phase: .paused)
      case .running:
        if self.stage == .paused || self.stage == .starting { self.stage = .running }
        self.sendState(phase: .running)
      case .ended:
        // Ended by anything: End on the Watch, the phone's command, or the system. Saved once, below.
        if !self.finishRequested { self.finishRequested = true; self.saveOnFinish = true }
        self.stage = .ending
        self.sendState(phase: .ended)
        await self.finish()
      default: break
      }
    }
  }

  nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
    Task { @MainActor in
      if !self.finishRequested { self.end(save: true) }
    }
  }

  /// Commands from the phone through the mirrored session.
  nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didReceiveDataFromRemoteWorkoutSession data: [Data]) {
    for d in data {
      guard let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let c = obj["cmd"] as? String, let cmd = PhoneCommand(rawValue: c) else { continue }
      Task { @MainActor in await self.handle(command: cmd) }
    }
  }

  nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didDisconnectFromRemoteDeviceWithError error: Error?) {
    // The phone went away. The Watch keeps recording; the mirror is re-established when the phone is back (reachability or its snapshot request).
  }
}

// MARK: - HKLiveWorkoutBuilderDelegate

extension WorkoutManager: HKLiveWorkoutBuilderDelegate {
  nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

  nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
    guard let hrType = HKQuantityType.quantityType(forIdentifier: .heartRate), collectedTypes.contains(hrType),
          let stats = workoutBuilder.statistics(for: hrType) else { return }
    let unit = HKUnit.count().unitDivided(by: .minute())
    let now = Date().timeIntervalSince1970 * 1000
    let current = stats.mostRecentQuantity()?.doubleValue(for: unit)
    let average = stats.averageQuantity()?.doubleValue(for: unit)
    Task { @MainActor in
      self.heartRate = current
      self.averageHeartRate = average
      self.hrAtMs = current == nil ? nil : now
      self.refreshPosition()
      // A fresh reading goes to the phone at once (its live heart rate), not at the next tick.
      if self.stage == .running { self.sendState() }
    }
  }
}
