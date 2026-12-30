import Flutter
import HealthKit

/// Platform channel for the Health data the `health` plugin cannot read: VO2 max, walking heart-rate
/// average, heart-rate recovery, cardio workouts with their heart-rate samples, and the date of
/// birth / biological sex characteristics. It also saves a cardio session with its
/// own workout type (`saveWorkout`). The plugin keeps handling everything else.
final class CardioHealthBridge {
  private let store = HKHealthStore()
  private let channel: FlutterMethodChannel

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "spotter/cardio_health", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in self?.handle(call, result) }
  }

  private var readTypes: Set<HKObjectType> {
    var t: Set<HKObjectType> = [HKObjectType.workoutType()]
    let ids: [HKQuantityTypeIdentifier] = [.vo2Max, .restingHeartRate, .heartRateVariabilitySDNN, .walkingHeartRateAverage, .heartRate]
    for id in ids { if let q = HKQuantityType.quantityType(forIdentifier: id) { t.insert(q) } }
    if #available(iOS 16.0, *), let q = HKQuantityType.quantityType(forIdentifier: .heartRateRecoveryOneMinute) { t.insert(q) }
    if let d = HKObjectType.characteristicType(forIdentifier: .dateOfBirth) { t.insert(d) }
    if let s = HKObjectType.characteristicType(forIdentifier: .biologicalSex) { t.insert(s) }
    return t
  }

  /// Everything Spotter ever asks for on this iPhone and on its Apple Watch (Recorder.swift asks for the same), in one sheet. The two share what was
  /// answered: with a list of its own, the Watch would show a second sheet and bring the question back here. A second sheet right after the first one is
  /// also lost by iOS and never answers.
  private var watchReads: Set<HKQuantityType> {
    [HKQuantityType(.activeEnergyBurned), HKQuantityType(.basalEnergyBurned), HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling)]
  }

  private var allReads: Set<HKObjectType> {
    let plugin: Set<HKObjectType> = [HKQuantityType(.bodyMass), HKQuantityType(.dietaryEnergyConsumed), HKQuantityType(.dietaryProtein), HKCategoryType(.sleepAnalysis)]
    return readTypes.union(plugin).union(watchReads)
  }

  private var allWrites: Set<HKSampleType> {
    var t: Set<HKSampleType> = [.workoutType(), HKQuantityType(.heartRate)]
    t.formUnion(watchReads)
    if #available(iOS 18.0, *) { t.insert(HKQuantityType(.workoutEffortScore)) }
    return t
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    guard HKHealthStore.isHealthDataAvailable() else { result(FlutterError(code: "unavailable", message: "Health unavailable", details: nil)); return }
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "requestAuthorization":
      store.requestAuthorization(toShare: allWrites, read: allReads) { ok, _ in DispatchQueue.main.async { result(ok) } }
    case "authStatus":
      // Whether the system would still show the permission sheet for the types Spotter reads: "shouldRequest" = never asked for at
      // least one of them (a type added after the first prompt), "unnecessary" = asked for all (granted or not: Health never says).
      store.getRequestStatusForAuthorization(toShare: allWrites, read: allReads) { status, _ in
        DispatchQueue.main.async { result(status == .shouldRequest ? "shouldRequest" : (status == .unnecessary ? "unnecessary" : "unknown")) }
      }
    case "latest":
      // The most recent sample of a quantity with no date limit (VO2 max samples can be weeks or months apart).
      guard let name = args["type"] as? String, let (type, unit) = quantity(name) else { result(NSNull()); return }
      let q = HKSampleQuery(sampleType: type, predicate: nil, limit: 1,
                            sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]) { _, samples, _ in
        let row = (samples as? [HKQuantitySample])?.first.map { s -> [String: Any] in
          ["from": s.startDate.timeIntervalSince1970 * 1000, "to": s.endDate.timeIntervalSince1970 * 1000, "value": s.quantity.doubleValue(for: unit)]
        }
        DispatchQueue.main.async { result(row ?? NSNull()) }
      }
      store.execute(q)
    case "saveWorkout": save(args, result)
    case "profile":
      var out: [String: Any] = [:]
      if let c = try? store.dateOfBirthComponents(), let d = Calendar.current.date(from: c) { out["dob"] = d.timeIntervalSince1970 * 1000 }
      if let s = try? store.biologicalSex().biologicalSex {
        out["sex"] = s == .male ? "male" : (s == .female ? "female" : "other")
      }
      result(out)
    case "quantity":
      guard let name = args["type"] as? String, let from = args["from"] as? Double, let to = args["to"] as? Double,
            let (type, unit) = quantity(name) else { result([]); return }
      let pred = HKQuery.predicateForSamples(withStart: Date(timeIntervalSince1970: from / 1000), end: Date(timeIntervalSince1970: to / 1000))
      let q = HKSampleQuery(sampleType: type, predicate: pred, limit: HKObjectQueryNoLimit,
                            sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]) { _, samples, _ in
        let rows = (samples as? [HKQuantitySample] ?? []).map { s -> [String: Any] in
          ["from": s.startDate.timeIntervalSince1970 * 1000, "to": s.endDate.timeIntervalSince1970 * 1000, "value": s.quantity.doubleValue(for: unit)]
        }
        DispatchQueue.main.async { result(rows) }
      }
      store.execute(q)
    case "hrSamples":
      // Heart-rate samples in a window, oldest first: [[ms, bpm], …]. Used live (latency: the Watch writes to Health every few seconds)
      // and after a session for the results.
      guard let from = args["from"] as? Double, let to = args["to"] as? Double,
            let hrType = HKQuantityType.quantityType(forIdentifier: .heartRate) else { result([]); return }
      let pred = HKQuery.predicateForSamples(withStart: Date(timeIntervalSince1970: from / 1000), end: Date(timeIntervalSince1970: to / 1000))
      let q = HKSampleQuery(sampleType: hrType, predicate: pred, limit: HKObjectQueryNoLimit,
                            sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]) { _, hs, _ in
        let unit = HKUnit.count().unitDivided(by: .minute())
        let rows = (hs as? [HKQuantitySample] ?? []).map { [$0.startDate.timeIntervalSince1970 * 1000, $0.quantity.doubleValue(for: unit)] }
        DispatchQueue.main.async { result(rows) }
      }
      store.execute(q)
    case "workouts":
      guard let from = args["from"] as? Double, let to = args["to"] as? Double else { result([]); return }
      let withHr = args["withHr"] as? Bool ?? false
      let pred = HKQuery.predicateForSamples(withStart: Date(timeIntervalSince1970: from / 1000), end: Date(timeIntervalSince1970: to / 1000))
      let q = HKSampleQuery(sampleType: .workoutType(), predicate: pred, limit: HKObjectQueryNoLimit,
                            sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]) { [weak self] _, samples, _ in
        guard let self = self else { return }
        let workouts = (samples as? [HKWorkout] ?? []).filter { Self.cardioTypes.contains($0.workoutActivityType) }
        let group = DispatchGroup()
        var rows: [[String: Any]] = []
        let lock = NSLock()
        for w in workouts {
          var row: [String: Any] = [
            "id": w.uuid.uuidString, "type": Self.typeName(w.workoutActivityType),
            "start": w.startDate.timeIntervalSince1970 * 1000, "end": w.endDate.timeIntervalSince1970 * 1000,
            "distanceM": w.totalDistance?.doubleValue(for: .meter()) ?? NSNull(),
            "indoor": (w.metadata?[HKMetadataKeyIndoorWorkout] as? Bool) ?? false,
          ]
          if withHr, let hrType = HKQuantityType.quantityType(forIdentifier: .heartRate) {
            group.enter()
            let p = HKQuery.predicateForSamples(withStart: w.startDate, end: w.endDate)
            let hq = HKSampleQuery(sampleType: hrType, predicate: p, limit: HKObjectQueryNoLimit,
                                   sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]) { _, hs, _ in
              let unit = HKUnit.count().unitDivided(by: .minute())
              row["hr"] = (hs as? [HKQuantitySample] ?? []).map { [$0.startDate.timeIntervalSince1970 * 1000, $0.quantity.doubleValue(for: unit)] }
              lock.lock(); rows.append(row); lock.unlock(); group.leave()
            }
            self.store.execute(hq)
          } else { lock.lock(); rows.append(row); lock.unlock() }
        }
        group.notify(queue: .main) { result(rows) }
      }
      store.execute(q)
    default: result(FlutterMethodNotImplemented)
    }
  }

  private func quantity(_ name: String) -> (HKQuantityType, HKUnit)? {
    let bpm = HKUnit.count().unitDivided(by: .minute())
    switch name {
    case "vo2Max": return HKQuantityType.quantityType(forIdentifier: .vo2Max).map { ($0, HKUnit(from: "ml/(kg*min)")) }
    case "restingHr": return HKQuantityType.quantityType(forIdentifier: .restingHeartRate).map { ($0, bpm) }
    case "walkingHr": return HKQuantityType.quantityType(forIdentifier: .walkingHeartRateAverage).map { ($0, bpm) }
    case "hrRecovery":
      if #available(iOS 16.0, *) { return HKQuantityType.quantityType(forIdentifier: .heartRateRecoveryOneMinute).map { ($0, bpm) } }
      return nil
    default: return nil
    }
  }

  /// A finished cardio session as a workout of its own type, for a session no Watch recorded. The person may have said no to it: false then.
  private func save(_ args: [String: Any], _ result: @escaping FlutterResult) {
    func done(_ ok: Bool) { DispatchQueue.main.async { result(ok) } }
    guard let from = args["start"] as? NSNumber, let to = args["end"] as? NSNumber, to.doubleValue > from.doubleValue,
          store.authorizationStatus(for: .workoutType()) == .sharingAuthorized else { done(false); return }
    let start = Date(timeIntervalSince1970: from.doubleValue / 1000), end = Date(timeIntervalSince1970: to.doubleValue / 1000)
    let indoor = args["indoor"] as? Bool ?? true
    let config = HKWorkoutConfiguration()
    config.activityType = Self.activity(args["activity"] as? String)
    config.locationType = indoor ? .indoor : .outdoor
    let builder = HKWorkoutBuilder(healthStore: store, configuration: config, device: .local())
    var meta: [String: Any] = [HKMetadataKeyIndoorWorkout: indoor]
    if let title = args["title"] as? String { meta[HKMetadataKeyWorkoutBrandName] = title }
    builder.beginCollection(withStart: start) { ok, _ in
      guard ok else { done(false); return }
      builder.addMetadata(meta) { _, _ in
        builder.endCollection(withEnd: end) { ok, _ in
          guard ok else { done(false); return }
          builder.finishWorkout { workout, _ in
            guard let workout else { done(false); return }
            self.rate(workout, args["effort"] as? NSNumber) { done(true) }
          }
        }
      }
    }
  }

  /// Puts how hard it was (1–10) on a saved workout. The workout is there either way.
  private func rate(_ workout: HKWorkout, _ effort: NSNumber?, _ then: @escaping () -> Void) {
    guard #available(iOS 18.0, *), let effort, store.authorizationStatus(for: HKQuantityType(.workoutEffortScore)) == .sharingAuthorized else { then(); return }
    let sample = HKQuantitySample(type: HKQuantityType(.workoutEffortScore), quantity: HKQuantity(unit: .appleEffortScore(), doubleValue: effort.doubleValue), start: workout.startDate, end: workout.endDate)
    store.relateWorkoutEffortSample(sample, with: workout, activity: nil) { _, _ in then() }
  }

  /// The workout type of a session's machine (the Watch app has the same table: App/Recorder.swift).
  static func activity(_ name: String?) -> HKWorkoutActivityType {
    switch name {
    case "running": return .running
    case "cycling": return .cycling
    case "elliptical": return .elliptical
    case "stairs": return .stairClimbing
    default: return .mixedCardio
    }
  }

  static let cardioTypes: Set<HKWorkoutActivityType> = [
    .running, .cycling, .elliptical, .stairClimbing, .stairs, .walking, .hiking, .mixedCardio, .highIntensityIntervalTraining,
    .swimming, .rowing, .crossTraining, .jumpRope, .stepTraining, .handCycling,
  ]

  static func typeName(_ t: HKWorkoutActivityType) -> String {
    switch t {
    case .running: return "running"
    case .cycling, .handCycling: return "cycling"
    case .elliptical: return "elliptical"
    case .stairClimbing, .stairs, .stepTraining: return "stairs"
    case .walking: return "walking"
    case .hiking: return "hiking"
    case .swimming: return "swimming"
    case .rowing: return "rowing"
    case .highIntensityIntervalTraining, .crossTraining, .jumpRope: return "hiit"
    case .mixedCardio: return "mixed"
    case .traditionalStrengthTraining, .functionalStrengthTraining, .coreTraining: return "strength"
    default: return "other"
    }
  }
}
