import Foundation
import WatchConnectivity

/// The Watch's end of the link. Everything the iPhone has not confirmed goes out together, in order: at once when it listens, and through the
/// system's queue when it does not.
final class PhoneLink: NSObject, WCSessionDelegate {
  var onLive: ((LiveState) -> Void)?
  var onPlan: ((Plan) -> Void)?
  var onReachable: ((Bool) -> Void)?

  private var session: WCSession { .default }
  private(set) var ready = false

  func start() {
    guard WCSession.isSupported() else { return }
    session.delegate = self
    session.activate()
  }

  var reachable: Bool { ready && session.isReachable }

  func hello() { if reachable { session.sendMessage(["hello": true], replyHandler: nil, errorHandler: nil) } }

  func send(_ commands: [Command]) {
    guard ready, !commands.isEmpty else { return }
    let encoder = JSONEncoder()
    let message: [String: Any] = ["commands": commands.compactMap { (try? encoder.encode($0)).flatMap { String(data: $0, encoding: .utf8) } }]
    if session.isReachable {
      session.sendMessage(message, replyHandler: { _ in }, errorHandler: { [weak self] _ in self?.queue(message) })
    } else {
      queue(message)
    }
  }

  private func queue(_ message: [String: Any]) {
    // The new one holds everything the waiting ones do.
    for t in session.outstandingUserInfoTransfers where t.userInfo["commands"] != nil { t.cancel() }
    session.transferUserInfo(message)
  }

  func beat(_ b: [String: Any]) { if reachable { session.sendMessage(["beat": b], replyHandler: nil, errorHandler: nil) } }

  private func take(_ m: [String: Any]) {
    let live: LiveState? = read(m["live"]), plan: Plan? = read(m["plan"])
    DispatchQueue.main.async {
      if let plan { self.onPlan?(plan) }
      if let live { self.onLive?(live) }
    }
  }

  private func read<T: Decodable>(_ raw: Any?) -> T? {
    guard let data = raw as? Data, let text = try? (data as NSData).decompressed(using: .zlib) as Data else { return nil }
    do { return try JSONDecoder().decode(T.self, from: text) } catch {
      print("Spotter: could not read \(T.self): \(error)")
      return nil
    }
  }

  func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
    ready = activationState == .activated
    take(session.receivedApplicationContext)
    sessionReachabilityDidChange(session)
  }

  func sessionReachabilityDidChange(_ session: WCSession) {
    let r = session.isReachable
    DispatchQueue.main.async { self.onReachable?(r) }
  }

  func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) { take(applicationContext) }
  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) { take(message) }
}
