import Flutter
import HealthKit

/// Platform channel for the Health data the `health` plugin cannot read: VO2 max, walking heart-rate
/// average, heart-rate recovery, cardio workouts with their heart-rate samples, and the date of
/// birth / biological sex characteristics. Read-only; the plugin keeps handling everything else.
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

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    guard HKHealthStore.isHealthDataAvailable() else { result(FlutterError(code: "unavailable", message: "Health unavailable", details: nil)); return }
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "requestAuthorization":
      store.requestAuthorization(toShare: [], read: readTypes) { ok, _ in DispatchQueue.main.async { result(ok) } }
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

  static let cardioTypes: Set<HKWorkoutActivityType> = [.running, .cycling, .elliptical, .stairClimbing, .stairs, .walking, .hiking, .mixedCardio, .highIntensityIntervalTraining]

  static func typeName(_ t: HKWorkoutActivityType) -> String {
    switch t {
    case .running: return "running"
    case .cycling: return "cycling"
    case .elliptical: return "elliptical"
    case .stairClimbing, .stairs: return "stairs"
    case .walking: return "walking"
    case .hiking: return "hiking"
    default: return "other"
    }
  }
}
