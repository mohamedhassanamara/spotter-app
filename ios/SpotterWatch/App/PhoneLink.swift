import Foundation
import WatchConnectivity

/// WatchConnectivity to the phone: the plan comes in here (application context, so it is there even when the phone sent it before this app
/// launched), commands come in as messages, and state goes out as messages (live) and as the application context (last known, so the
/// phone finds the final state after a reconnect). The mirrored workout session is the primary channel for live data; this is the fallback.
final class PhoneLink: NSObject, WCSessionDelegate {
  static let shared = PhoneLink()

  var onPlan: ((SessionPlan) -> Void)?
  var onCommand: ((PhoneCommand) -> Void)?
  var onReachability: ((Bool) -> Void)?

  private let planKey = "spotter.plan"

  var isReachable: Bool { WCSession.isSupported() && WCSession.default.isReachable }

  func activate() {
    guard WCSession.isSupported() else { return }
    WCSession.default.delegate = self
    WCSession.default.activate()
  }

  /// The plan the phone sent last (kept across launches).
  var latestPlan: SessionPlan? {
    if let dict = WCSession.default.receivedApplicationContext["plan"] as? [String: Any], let plan = Wire.decode(SessionPlan.self, from: dict) { return plan }
    if let data = UserDefaults.standard.data(forKey: planKey), let plan = try? JSONDecoder().decode(SessionPlan.self, from: data) { return plan }
    return nil
  }

  private func store(_ plan: SessionPlan) {
    if let data = try? JSONEncoder().encode(plan) { UserDefaults.standard.set(data, forKey: planKey) }
  }

  /// Live state: a message when the phone is reachable; always the application context (the last known state).
  func send(_ state: WatchState) {
    guard WCSession.isSupported(), WCSession.default.activationState == .activated, let dict = Wire.encode(state) else { return }
    if WCSession.default.isReachable { WCSession.default.sendMessage(["state": dict], replyHandler: nil, errorHandler: nil) }
    if state.phase != .running { try? WCSession.default.updateApplicationContext(["state": dict]) }
  }

  // MARK: WCSessionDelegate

  func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
    if let plan = latestPlan { store(plan); DispatchQueue.main.async { self.onPlan?(plan) } }
  }

  func sessionReachabilityDidChange(_ session: WCSession) {
    let r = session.isReachable
    DispatchQueue.main.async { self.onReachability?(r) }
  }

  func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
    handle(applicationContext)
  }

  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
    handle(message)
  }

  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
    handle(userInfo)
  }

  private func handle(_ dict: [String: Any]) {
    if let p = dict["plan"] as? [String: Any], let plan = Wire.decode(SessionPlan.self, from: p) {
      store(plan)
      DispatchQueue.main.async { self.onPlan?(plan) }
    }
    if let c = dict["cmd"] as? String, let cmd = PhoneCommand(rawValue: c) {
      DispatchQueue.main.async { self.onCommand?(cmd) }
    }
  }
}
