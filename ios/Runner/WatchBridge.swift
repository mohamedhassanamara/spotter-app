import Flutter
import HealthKit
import WatchConnectivity

/// The iPhone's native end of the Watch link. It carries messages and keeps the Watch's commands safe on disk until Dart has carried them
/// out; what they mean is decided in lib/features/watch/data/watch_sync.dart.
///
///   channel `spotter/watch`         status · push{live, plan?} · inbox · ack{ids} · launch{activity?, indoor?}
///   events  `spotter/watch/events`  {type: status, …} · {type: inbox} · {type: beat, …} · {type: hello}
final class WatchBridge: NSObject {
  private let channel: FlutterMethodChannel
  private let events: FlutterEventChannel
  private var sink: FlutterEventSink?
  private let health = HKHealthStore()
  private let queue = DispatchQueue(label: "spotter.watch.inbox")
  private var live: Data?
  private var plan: Data?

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
  }

  // MARK: Dart → Watch

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "status": result(status())
    case "push":
      push(live: args["live"] as? String, plan: args["plan"] as? String)
      result(nil)
    case "inbox": result(queue.sync { Self.read().map { $0.json } })
    case "ack":
      let ids = Set(args["ids"] as? [String] ?? [])
      queue.sync { Self.write(Self.read().filter { !ids.contains($0.id) }) }
      result(nil)
    case "launch":
      let c = HKWorkoutConfiguration()
      let activity = args["activity"] as? String
      c.activityType = activity == nil ? .traditionalStrengthTraining : CardioHealthBridge.activity(activity)
      c.locationType = args["indoor"] as? Bool ?? true ? .indoor : .outdoor
      guard HKHealthStore.isHealthDataAvailable(), WCSession.isSupported(), WCSession.default.isWatchAppInstalled else { result(false); return }
      health.startWatchApp(with: c) { ok, _ in DispatchQueue.main.async { result(ok) } }
    default: result(FlutterMethodNotImplemented)
    }
  }

  private func status() -> [String: Any] {
    guard WCSession.isSupported() else { return ["supported": false] }
    let s = WCSession.default, on = s.activationState == .activated
    return ["supported": true, "paired": on && s.isPaired, "installed": on && s.isPaired && s.isWatchAppInstalled, "reachable": on && s.isReachable]
  }

  private func pack(_ text: String) -> Data? { try? (Data(text.utf8) as NSData).compressed(using: .zlib) as Data }

  /// The newest state always waits for the Watch in the application context; a Watch that is listening gets it straight away too.
  private func push(live text: String?, plan planText: String?) {
    if let text { live = pack(text) }
    if let planText { plan = pack(planText) }
    guard WCSession.isSupported() else { return }
    let s = WCSession.default
    guard s.activationState == .activated, s.isPaired, s.isWatchAppInstalled else { return }
    var context: [String: Any] = [:]
    if let live { context["live"] = live }
    if let plan { context["plan"] = plan }
    try? s.updateApplicationContext(context)
    if s.isReachable, let live {
      var message: [String: Any] = ["live": live]
      if planText != nil, let plan, live.count + plan.count < 60_000 { message["plan"] = plan }
      s.sendMessage(message, replyHandler: nil, errorHandler: nil)
    }
  }

  // MARK: the inbox

  private static let file: URL = {
    let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder.appendingPathComponent("watch-inbox.json")
  }()

  private static func read() -> [(id: String, json: String)] {
    guard let data = try? Data(contentsOf: file), let list = try? JSONSerialization.jsonObject(with: data) as? [[String: String]] else { return [] }
    return list.compactMap { d in d["id"].flatMap { id in d["json"].map { (id, $0) } } }
  }

  private static func write(_ list: [(id: String, json: String)]) {
    guard let data = try? JSONSerialization.data(withJSONObject: list.map { ["id": $0.id, "json": $0.json] }) else { return }
    try? data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
  }

  /// Every message carries all the commands the Watch still waits for, so none can overtake another.
  private func receive(_ message: [String: Any]) {
    if let list = message["commands"] as? [String] {
      queue.sync {
        var all = Self.read()
        let known = Set(all.map { $0.id })
        for json in list {
          guard let d = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any], let id = d["id"] as? String, !known.contains(id) else { continue }
          all.append((id, json))
        }
        Self.write(all)
      }
      emit(["type": "inbox"])
    }
    if var beat = message["beat"] as? [String: Any] {
      beat["type"] = "beat"
      emit(beat)
    }
    if message["hello"] != nil { emit(["type": "hello"]) }
  }

  private func emit(_ event: [String: Any]) { DispatchQueue.main.async { self.sink?(event) } }
}

extension WatchBridge: FlutterStreamHandler {
  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    emit(status().merging(["type": "status"]) { a, _ in a })
    emit(["type": "inbox"])
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }
}

extension WatchBridge: WCSessionDelegate {
  private func statusChanged() { emit(status().merging(["type": "status"]) { a, _ in a }) }

  func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) { statusChanged() }
  func sessionDidBecomeInactive(_ session: WCSession) {}
  func sessionDidDeactivate(_ session: WCSession) { session.activate() }
  func sessionReachabilityDidChange(_ session: WCSession) { statusChanged() }
  func sessionWatchStateDidChange(_ session: WCSession) { statusChanged() }

  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) { receive(message) }
  func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
    receive(message)
    replyHandler([:])
  }
  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) { receive(userInfo) }
}
