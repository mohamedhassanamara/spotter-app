import Flutter
import HealthKit
import WatchConnectivity

/// The phone's end of the Spotter Watch app (`ios/SpotterWatch`): hands it the snapshot of routines, plan and settings (WatchConnectivity
/// application context, a file when it is large), keeps what the Watch sends back (finished workouts, queued reliably by the system) until
/// Dart has merged it, and mirrors a workout that was started on the Watch (read only).
///
/// The phone NEVER starts the Watch app and never mirrors a workout of its own: there is no `startWatchApp` and no outgoing mirroring here.
///
///   channel `spotter/watch`        status · pushSnapshot{json,seq} · drainInbox · ack{ids}
///   events  `spotter/watch/events` {type: status, ...} · {type: inbox} · {type: live, state} · {type: mirror, connected}
final class WatchBridge: NSObject {
  private let store = HKHealthStore()
  private let channel: FlutterMethodChannel
  private let events: FlutterEventChannel
  private var sink: FlutterEventSink?
  private var backlog: [[String: Any]] = []
  private var mirrored: HKWorkoutSession?
  private let defaults = UserDefaults.standard
  private let inboxKey = "spotter.watch.inbox"
  private let fileThreshold = 100_000

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "spotter/watch", binaryMessenger: messenger)
    events = FlutterEventChannel(name: "spotter/watch/events", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in self?.handle(call, result) }
    events.setStreamHandler(self)
    if WCSession.isSupported() {
      WCSession.default.delegate = self
      WCSession.default.activate()
    }
    // A workout started on the Watch asks the phone to mirror it. Set at launch: the system can launch the app in the background for it.
    if #available(iOS 17.0, *) {
      store.workoutSessionMirroringStartHandler = { [weak self] session in DispatchQueue.main.async { self?.attach(session) } }
    }
  }

  // MARK: Dart → native

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "status": result(statusMap())
    case "pushSnapshot":
      guard let json = args["json"] as? String, let seq = args["seq"] as? Int else { result("unavailable"); return }
      result(push(json: json, seq: seq))
    case "drainInbox": result(inbox().map { ["id": $0.id, "json": $0.json] })
    case "ack":
      remove(ids: args["ids"] as? [String] ?? [])
      result(nil)
    default: result(FlutterMethodNotImplemented)
    }
  }

  private func statusMap() -> [String: Any] {
    guard WCSession.isSupported() else { return ["supported": false] }
    let s = WCSession.default
    return [
      "supported": true,
      "paired": s.isPaired,
      "appInstalled": s.isWatchAppInstalled,
      "reachable": s.isReachable,
      "activated": s.activationState == .activated,
    ]
  }

  /// The latest snapshot goes by application context (delivered in the background, only the newest is kept). A large one goes as a file; the
  /// context then only says which sequence number to expect.
  private func push(json: String, seq: Int) -> String {
    guard WCSession.isSupported() else { return "unavailable" }
    let s = WCSession.default
    guard s.activationState == .activated, s.isPaired, s.isWatchAppInstalled, let data = json.data(using: .utf8) else { return "unavailable" }
    do {
      if data.count <= fileThreshold {
        try s.updateApplicationContext(["snapshot": data, "seq": seq, "schema": 1])
        return "context"
      }
      let url = FileManager.default.temporaryDirectory.appendingPathComponent("snapshot-\(seq).json")
      try data.write(to: url, options: .atomic)
      s.transferFile(url, metadata: ["kind": "snapshot", "seq": seq, "schema": 1])
      try s.updateApplicationContext(["fileSeq": seq, "schema": 1])
      return "file"
    } catch {
      return "unavailable"
    }
  }

  // MARK: inbox (what the Watch finished, kept until Dart has merged it)

  private func inbox() -> [(id: String, json: String)] {
    (defaults.array(forKey: inboxKey) as? [[String: String]] ?? []).compactMap { d in
      guard let id = d["id"], let json = d["json"] else { return nil }
      return (id, json)
    }
  }

  private func store(id: String, json: String) {
    var all = defaults.array(forKey: inboxKey) as? [[String: String]] ?? []
    if all.contains(where: { $0["id"] == id }) { return }
    all.append(["id": id, "json": json])
    defaults.set(all, forKey: inboxKey)
    emit(["type": "inbox"])
  }

  private func remove(ids: [String]) {
    var all = defaults.array(forKey: inboxKey) as? [[String: String]] ?? []
    all.removeAll { ids.contains($0["id"] ?? "") }
    defaults.set(all, forKey: inboxKey)
  }

  // MARK: native → Dart

  private func emit(_ event: [String: Any]) {
    DispatchQueue.main.async {
      if let sink = self.sink { sink(event) } else {
        // Only the newest live state matters; the rest queue up to a point.
        if event["type"] as? String == "live" { self.backlog.removeAll { $0["type"] as? String == "live" } }
        self.backlog.append(event)
        if self.backlog.count > 50 { self.backlog.removeFirst() }
      }
    }
  }

  @available(iOS 17.0, *)
  private func attach(_ session: HKWorkoutSession) {
    mirrored?.end()
    mirrored = session
    session.delegate = self
    emit(["type": "mirror", "connected": true])
  }

  private func live(_ data: Data) {
    if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] { emit(["type": "live", "state": obj]) }
  }
}

// MARK: - events

extension WatchBridge: FlutterStreamHandler {
  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    for e in backlog { events(e) }
    backlog.removeAll()
    if !inbox().isEmpty { events(["type": "inbox"]) }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }
}

// MARK: - the mirrored session (read only)

@available(iOS 17.0, *)
extension WatchBridge: HKWorkoutSessionDelegate {
  func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
    if toState == .ended || toState == .stopped {
      if mirrored === workoutSession { mirrored = nil }
      emit(["type": "mirror", "connected": false])
    }
  }

  func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
    emit(["type": "mirror", "connected": false])
  }

  func workoutSession(_ workoutSession: HKWorkoutSession, didReceiveDataFromRemoteWorkoutSession data: [Data]) {
    for d in data { live(d) }
  }

  func workoutSession(_ workoutSession: HKWorkoutSession, didDisconnectFromRemoteDeviceWithError error: Error?) {
    // The Watch keeps recording; it re-establishes the mirror and resends the full state when the phone is back.
    if mirrored === workoutSession { mirrored = nil }
    emit(["type": "mirror", "connected": false])
  }
}

// MARK: - WatchConnectivity

extension WatchBridge: WCSessionDelegate {
  private func status() { emit(statusMap().merging(["type": "status"]) { a, _ in a }) }

  func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) { status() }
  func sessionDidBecomeInactive(_ session: WCSession) { status() }
  func sessionDidDeactivate(_ session: WCSession) { session.activate() }
  func sessionReachabilityDidChange(_ session: WCSession) { status() }
  func sessionWatchStateDidChange(_ session: WCSession) { status() }

  /// Finished workouts: queued by the system until the app is there, so none is lost while the app is not running.
  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
    if let id = userInfo["id"] as? String, let json = userInfo["json"] as? String { store(id: id, json: json) }
  }

  /// Live state over the fallback channel (the mirrored session is the main one).
  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
    if let json = message["live"] as? String, let d = json.data(using: .utf8) { live(d) }
    if let id = message["id"] as? String, let json = message["json"] as? String { store(id: id, json: json) }
  }
}
