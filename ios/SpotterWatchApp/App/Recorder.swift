import Foundation
import HealthKit

/// Records a workout or a cardio session the way the Workout app does: a live session that keeps the sensors and this app awake, and one Health workout at the end with
/// heart rate, calories, the exercises as segments and how hard it was.
@MainActor
final class Recorder: NSObject {
  enum State { case idle, starting, running, paused, ending }

  var onHeart: ((Double, Date) -> Void)?
  var onEnergy: ((Double) -> Void)?
  var onDistance: ((Double) -> Void)?
  var onState: ((State) -> Void)?

  private let store = HKHealthStore()
  private var session: HKWorkoutSession?
  private var builder: HKLiveWorkoutBuilder?
  private var stopped: CheckedContinuation<Void, Never>?
  private(set) var state = State.idle { didSet { if state != oldValue { onState?(state) } } }

  var isRecording: Bool { state == .running || state == .paused }

  /// The workout type of a session, as the iPhone has it (Runner/CardioHealthBridge.swift).
  static func activity(_ run: CardioRun?) -> HKWorkoutActivityType {
    guard let run else { return .traditionalStrengthTraining }
    switch run.activity {
    case "running": return .running
    case "cycling": return .cycling
    case "elliptical": return .elliptical
    case "stairs": return .stairClimbing
    default: return .mixedCardio
    }
  }

  nonisolated private static let distances = [HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling)]

  /// Lifting and cardio ask for the same, so nobody sees the sheet a second time at their first run.
  private static var share: Set<HKSampleType> {
    var s: Set<HKSampleType> = [.workoutType(), HKQuantityType(.activeEnergyBurned), HKQuantityType(.basalEnergyBurned), HKQuantityType(.heartRate)]
    s.formUnion(distances)
    if #available(watchOS 11.0, *) { s.insert(HKQuantityType(.workoutEffortScore)) }
    return s
  }

  private static var read: Set<HKObjectType> {
    let s: Set<HKObjectType> = [.workoutType(), HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned), HKQuantityType(.basalEnergyBurned)]
    return s.union(distances)
  }

  /// Starts recording a workout that began at [start]. False when Health is not available or not allowed.
  func start(at start: Date, name: String, run: CardioRun?) async -> Bool {
    guard state == .idle, HKHealthStore.isHealthDataAvailable() else { return false }
    state = .starting
    try? await store.requestAuthorization(toShare: Self.share, read: Self.read)
    guard store.authorizationStatus(for: .workoutType()) == .sharingAuthorized else { state = .idle; return false }
    do {
      let c = HKWorkoutConfiguration()
      c.activityType = Self.activity(run)
      c.locationType = run?.indoor ?? true ? .indoor : .outdoor
      let s = try HKWorkoutSession(healthStore: store, configuration: c), b = s.associatedWorkoutBuilder()
      b.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: c)
      attach(s, b)
      let from = min(start, Date())
      s.startActivity(with: from)
      try await b.beginCollection(at: from)
      try? await b.addMetadata([HKMetadataKeyWorkoutBrandName: name, HKMetadataKeyIndoorWorkout: run?.indoor ?? true])
      state = .running
      return true
    } catch {
      session?.end()
      clear()
      return false
    }
  }

  private func attach(_ s: HKWorkoutSession, _ b: HKLiveWorkoutBuilder) {
    session = s
    builder = b
    s.delegate = self
    b.delegate = self
  }

  private func clear() {
    session = nil
    builder = nil
    state = .idle
  }

  /// Takes up the session that was running when the app was closed.
  func recover() async -> Bool {
    guard state == .idle, let s = try? await store.recoverActiveWorkoutSession() else { return false }
    let b = s.associatedWorkoutBuilder()
    b.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: s.workoutConfiguration)
    attach(s, b)
    state = s.state == .paused ? .paused : .running
    return true
  }

  func pause() { session?.pause() }
  func resume() { session?.resume() }

  /// Ends the recording at [end] and saves it. True when Health has the workout.
  func finish(at end: Date, segments: [DateInterval], effort: Int?) async -> Bool {
    guard let s = session, let b = builder, isRecording else { return false }
    let to = max(min(end, Date()), (b.startDate ?? end).addingTimeInterval(1))
    state = .ending
    await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
      stopped = c
      s.stopActivity(with: to)
      // The system always answers; if it ever does not, the workout is saved all the same.
      Task {
        try? await Task.sleep(for: .seconds(5))
        self.release()
      }
    }
    var saved = false
    do {
      if !segments.isEmpty { try? await b.addWorkoutEvents(segments.map { HKWorkoutEvent(type: .segment, dateInterval: $0, metadata: nil) }) }
      try await b.endCollection(at: to)
      let workout = try await b.finishWorkout()
      saved = true
      if let workout {
        await removePartialCopies(of: workout)
        if let effort { await rate(workout, effort) }
      }
    } catch { print("Spotter: could not save the workout: \(error)") }
    s.end()
    clear()
    return saved
  }

  /// When the app was closed in the middle and its session could not be taken up again, the system saved what there was as a workout of its own. This one
  /// has the same start and covers all of it, so the partial one goes. Only this app's own workouts are looked at.
  private func removePartialCopies(of workout: HKWorkout) async {
    let near = HKQuery.predicateForSamples(withStart: workout.startDate.addingTimeInterval(-1), end: workout.startDate.addingTimeInterval(1), options: .strictStartDate)
    let own = NSCompoundPredicate(andPredicateWithSubpredicates: [near, HKQuery.predicateForObjects(from: .default())])
    let found = try? await HKSampleQueryDescriptor(predicates: [.workout(own)], sortDescriptors: []).result(for: store)
    let partial = (found ?? []).filter { $0.uuid != workout.uuid && $0.endDate <= workout.endDate }
    if !partial.isEmpty { try? await store.delete(partial) }
  }

  private func rate(_ workout: HKWorkout, _ effort: Int) async {
    guard #available(watchOS 11.0, *), store.authorizationStatus(for: HKQuantityType(.workoutEffortScore)) == .sharingAuthorized else { return }
    let sample = HKQuantitySample(type: HKQuantityType(.workoutEffortScore), quantity: HKQuantity(unit: .appleEffortScore(), doubleValue: Double(effort)), start: workout.startDate, end: workout.endDate)
    _ = try? await store.relateWorkoutEffortSample(sample, with: workout, activity: nil)
  }

  func discard() {
    guard let s = session else { return }
    s.end()
    builder?.discardWorkout()
    clear()
  }

  private func release() {
    stopped?.resume()
    stopped = nil
  }
}

extension Recorder: HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
  nonisolated func workoutSession(_ s: HKWorkoutSession, didChangeTo to: HKWorkoutSessionState, from: HKWorkoutSessionState, date: Date) {
    Task { @MainActor in
      guard s === self.session else { return }
      switch to {
      case .running: if self.state == .paused { self.state = .running }
      case .paused: if self.state == .running { self.state = .paused }
      case .stopped, .ended: self.release()
      default: break
      }
    }
  }

  nonisolated func workoutSession(_ s: HKWorkoutSession, didFailWithError error: Error) {
    Task { @MainActor in
      guard s === self.session else { return }
      self.release()
      if self.isRecording {
        self.builder?.discardWorkout()
        self.clear()
      }
    }
  }

  nonisolated func workoutBuilder(_ b: HKLiveWorkoutBuilder, didCollectDataOf types: Set<HKSampleType>) {
    let heart = HKQuantityType(.heartRate), energy = HKQuantityType(.activeEnergyBurned)
    if types.contains(heart), let s = b.statistics(for: heart), let q = s.mostRecentQuantity() {
      let bpm = q.doubleValue(for: .count().unitDivided(by: .minute())), at = s.mostRecentQuantityDateInterval()?.end ?? Date()
      Task { @MainActor in self.onHeart?(bpm, at) }
    }
    if types.contains(energy), let q = b.statistics(for: energy)?.sumQuantity() {
      let kcal = q.doubleValue(for: .kilocalorie())
      Task { @MainActor in self.onEnergy?(kcal) }
    }
    for d in Self.distances where types.contains(d) {
      guard let q = b.statistics(for: d)?.sumQuantity() else { continue }
      let metres = q.doubleValue(for: .meter())
      Task { @MainActor in self.onDistance?(metres) }
    }
  }

  nonisolated func workoutBuilderDidCollectEvent(_ b: HKLiveWorkoutBuilder) {}
}
