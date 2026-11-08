import Flutter
import HealthKit
import WatchConnectivity

/// The phone's side of the Spotter Watch app (`ios/SpotterWatch`): starts the Watch app and its workout session, sends the plan and the
/// commands, and receives the Watch's state (live heart rate, elapsed time, step) from the mirrored workout session, with WatchConnectivity as
/// the fallback channel. Dart side: `lib/features/cardio/data/watch_session_service.dart`.
///
///   channel `spotter/watch`        status · authorize · start{plan} · send{cmd} · lastState
///   events  `spotter/watch/events` {type: state, state: {...}, via: mirror|wc} · {type: reachability, reachable} · {type: mirror, connected}
final class WatchBridge: NSObject {
  private let store = HKHealthStore()
  private let channel: FlutterMethodChannel
  private let events: FlutterEventChannel
  private var sink: FlutterEventSink?
  private var backlog: [[String: Any]] = []
  private var mirrored: HKWorkoutSession?
  private var lastState: [String: Any]?
  private var lastStateAt: Date?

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
    // The Watch starts mirroring; this runs at launch too (the system can launch the app in the background for it), so it is set here.
    if #available(iOS 17.0, *) {
      store.workoutSessionMirroringStartHandler = { [weak self] session in DispatchQueue.main.async { self?.attach(session) } }
    }
  }

  // MARK: Dart → native

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    guard #available(iOS 17.0, *) else { result(FlutterError(code: "unsupported", message: "Needs iOS 17", details: nil)); return }
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "status":
      let wc = WCSession.isSupported() ? WCSession.default : nil
      result([
        "supported": wc != nil,
        "paired": wc?.isPaired ?? false,
        "appInstalled": wc?.isWatchAppInstalled ?? false,
        "reachable": wc?.isReachable ?? false,
        "mirrored": mirrored != nil,
      ])
    case "authorize":
      var share: Set<HKSampleType> = [HKObjectType.workoutType()]
      var read: Set<HKObjectType> = [HKObjectType.workoutType()]
      for id in [HKQuantityTypeIdentifier.heartRate, .activeEnergyBurned] {
        if let t = HKQuantityType.quantityType(forIdentifier: id) { share.insert(t); read.insert(t) }
      }
      store.requestAuthorization(toShare: share, read: read) { ok, _ in DispatchQueue.main.async { result(ok) } }
    case "start":
      guard let plan = args["plan"] as? [String: Any] else { result(FlutterError(code: "args", message: "no plan", details: nil)); return }
      start(plan: plan, result: result)
    case "send":
      guard let cmd = args["cmd"] as? String else { result(false); return }
      send(command: cmd)
      result(true)
    case "lastState":
      if let s = lastState, let at = lastStateAt { result(["state": s, "ageMs": Date().timeIntervalSince(at) * 1000]) } else { result(nil) }
    default: result(FlutterMethodNotImplemented)
    }
  }

  /// Plan first (application context: it is there even if the Watch app is not running yet), then launch the Watch app with the workout
  /// configuration; the Watch starts the session by itself.
  private func start(plan: [String: Any], result: @escaping FlutterResult) {
    lastState = nil
    if WCSession.isSupported(), WCSession.default.activationState == .activated {
      try? WCSession.default.updateApplicationContext(["plan": plan])
      if WCSession.default.isReachable { WCSession.default.sendMessage(["plan": plan], replyHandler: nil, errorHandler: nil) }
    }
    let config = HKWorkoutConfiguration()
    switch plan["activity"] as? String ?? "" {
    case "running": config.activityType = .running
    case "cycling": config.activityType = .cycling
    case "elliptical": config.activityType = .elliptical
    case "stairs": config.activityType = .stairClimbing
    case "walking": config.activityType = .walking
    default: config.activityType = .mixedCardio
    }
    config.locationType = (plan["indoor"] as? Bool ?? true) ? .indoor : .outdoor
    store.startWatchApp(with: config) { ok, error in
      DispatchQueue.main.async { result(["started": ok, "error": error?.localizedDescription as Any]) }
    }
  }

  /// A command goes through the mirrored session when there is one, and through WatchConnectivity as well (queued when the Watch is not
  /// reachable). The Watch treats every command idempotently, so a double delivery does nothing twice.
  private func send(command: String) {
    if #available(iOS 17.0, *), let m = mirrored, m.state == .running || m.state == .paused,
       let data = try? JSONSerialization.data(withJSONObject: ["cmd": command]) {
      m.sendToRemoteWorkoutSession(data: data) { _, _ in }
    }
    guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
    if WCSession.default.isReachable {
      WCSession.default.sendMessage(["cmd": command], replyHandler: nil, errorHandler: nil)
    } else {
      WCSession.default.transferUserInfo(["cmd": command])
    }
  }

  // MARK: native → Dart

  private func emit(_ event: [String: Any]) {
    DispatchQueue.main.async {
      if let sink = self.sink { sink(event) } else { self.backlog.append(event); if self.backlog.count > 50 { self.backlog.removeFirst() } }
    }
  }

  private func received(state: [String: Any], via: String) {
    lastState = state
    lastStateAt = Date()
    emit(["type": "state", "state": state, "via": via])
  }

  @available(iOS 17.0, *)
  private func attach(_ session: HKWorkoutSession) {
    mirrored = session
    session.delegate = self
    emit(["type": "mirror", "connected": true])
  }
}

// MARK: - events

extension WatchBridge: FlutterStreamHandler {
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

// MARK: - the mirrored session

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
    for d in data {
      if let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] { received(state: obj, via: "mirror") }
    }
  }

  func workoutSession(_ workoutSession: HKWorkoutSession, didDisconnectFromRemoteDeviceWithError error: Error?) {
    // The Watch keeps recording. The phone says "reconnecting" and asks for the mirror again (Dart's backoff).
    if mirrored === workoutSession { mirrored = nil }
    emit(["type": "mirror", "connected": false])
  }
}

// MARK: - WatchConnectivity (the fallback channel)

extension WatchBridge: WCSessionDelegate {
  func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
    emit(["type": "reachability", "reachable": session.isReachable])
  }

  func sessionDidBecomeInactive(_ session: WCSession) {}

  func sessionDidDeactivate(_ session: WCSession) { session.activate() }

  func sessionReachabilityDidChange(_ session: WCSession) {
    emit(["type": "reachability", "reachable": session.isReachable])
  }

  func sessionWatchStateDidChange(_ session: WCSession) {
    emit(["type": "reachability", "reachable": session.isReachable])
  }

  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
    if let s = message["state"] as? [String: Any] { received(state: s, via: "wc") }
  }

  func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
    if let s = applicationContext["state"] as? [String: Any] { received(state: s, via: "wc") }
  }

  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
    if let s = userInfo["state"] as? [String: Any] { received(state: s, via: "wc") }
  }
}
