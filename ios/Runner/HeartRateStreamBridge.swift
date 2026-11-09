import Flutter
import HealthKit

/// The live heart rate of a cardio session, from Apple Health only: the samples the Watch's Workout app writes. An `HKAnchoredObjectQuery`
/// with an update handler delivers every new sample as it arrives in Health (with its own timestamp, so Dart can show its age and measure the
/// real sync delay). Background delivery is requested too, so Health wakes the app for new samples while it is not in front.
///
///   channel `spotter/cardio_hr`         start{from: ms} · stop
///   events  `spotter/cardio_hr/events`  {arrivedMs, samples: [[sampleMs, bpm], …]}
final class HeartRateStreamBridge: NSObject, FlutterStreamHandler {
  private let store = HKHealthStore()
  private let channel: FlutterMethodChannel
  private let events: FlutterEventChannel
  private var sink: FlutterEventSink?
  private var query: HKAnchoredObjectQuery?
  private var backlog: [[String: Any]] = []

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "spotter/cardio_hr", binaryMessenger: messenger)
    events = FlutterEventChannel(name: "spotter/cardio_hr/events", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in self?.handle(call, result) }
    events.setStreamHandler(self)
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    guard HKHealthStore.isHealthDataAvailable(), let hr = HKQuantityType.quantityType(forIdentifier: .heartRate) else { result(false); return }
    switch call.method {
    case "start":
      let from = ((call.arguments as? [String: Any])?["from"] as? Double).map { Date(timeIntervalSince1970: $0 / 1000) } ?? Date()
      start(type: hr, from: from)
      result(true)
    case "stop":
      stop(type: hr)
      result(true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func start(type: HKQuantityType, from: Date) {
    stop(type: type, keepDelivery: true)
    let predicate = HKQuery.predicateForSamples(withStart: from, end: nil, options: .strictStartDate)
    let unit = HKUnit.count().unitDivided(by: .minute())
    let handler: (HKAnchoredObjectQuery, [HKSample]?, [HKDeletedObject]?, HKQueryAnchor?, Error?) -> Void = { [weak self] _, samples, _, _, _ in
      guard let self, let quantities = samples as? [HKQuantitySample], !quantities.isEmpty else { return }
      let rows = quantities.map { [$0.startDate.timeIntervalSince1970 * 1000, $0.quantity.doubleValue(for: unit)] }
      self.emit(["arrivedMs": Date().timeIntervalSince1970 * 1000, "samples": rows])
    }
    let q = HKAnchoredObjectQuery(type: type, predicate: predicate, anchor: nil, limit: HKObjectQueryNoLimit, resultsHandler: handler)
    q.updateHandler = handler
    store.execute(q)
    query = q
    // Wakes the app for new samples while it is in the background (needs the HealthKit background-delivery entitlement; ignored without it).
    store.enableBackgroundDelivery(for: type, frequency: .immediate) { _, _ in }
  }

  private func stop(type: HKQuantityType, keepDelivery: Bool = false) {
    if let q = query { store.stop(q) }
    query = nil
    if !keepDelivery { store.disableBackgroundDelivery(for: type) { _, _ in } }
  }

  private func emit(_ event: [String: Any]) {
    DispatchQueue.main.async {
      if let sink = self.sink { sink(event) } else { self.backlog.append(event); if self.backlog.count > 100 { self.backlog.removeFirst() } }
    }
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    for e in backlog { events(e) }
    backlog.removeAll()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }
}
