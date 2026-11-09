import Combine
import Foundation
import WatchConnectivity
#if canImport(WatchCore)
import WatchCore
#endif

/// The Watch's end of the connection to the iPhone app. Receives the snapshot (application context, or a transferred file when it is large),
/// keeps it on disk, and sends finished workouts reliably (queued transfers, re-sent from an outbox until the phone has merged them).
/// Nothing here is needed to work out: the Watch is standalone.
final class PhoneLink: NSObject, ObservableObject, WCSessionDelegate {
  static let shared = PhoneLink()

  @Published private(set) var snapshot: Snapshot?
  @Published private(set) var snapshotReceivedAt: Date?
  @Published private(set) var reachable = false
  @Published private(set) var newerSchemaSeen = false
  private var localNext: LocalNext? = Disk.load(LocalNext.self, Disk.localNext)

  var onReachable: (() -> Void)?

  override init() {
    super.init()
    if let d = Disk.read(Disk.snapshot), let s = try? Snapshot.decode(d) {
      snapshot = s
      snapshotReceivedAt = (try? FileManager.default.attributesOfItem(atPath: Disk.url(Disk.snapshot).path)[.modificationDate]) as? Date
    }
  }

  func activate() {
    guard WCSession.isSupported() else { return }
    WCSession.default.delegate = self
    WCSession.default.activate()
  }

  // MARK: snapshot

  /// The date the data was made: shown as "Synced 2 h ago".
  var syncedAt: Date? { snapshot.map { $0.generatedAt > 0 ? $0.generatedDate : (snapshotReceivedAt ?? .distantPast) } }

  /// The routine to offer first: the local pointer (advanced after a workout here) while it is newer than the snapshot, else the phone's.
  var nextRoutine: RoutineSpec? {
    guard let s = snapshot else { return nil }
    if let l = localNext, s.generatedDate < l.at, let r = s.routine(id: l.routineId) { return r }
    return s.nextRoutine
  }

  // MARK: cardio

  private var cardioLocal: CardioLocalState = Disk.load(CardioLocalState.self, Disk.cardioLocal) ?? CardioLocalState()

  /// The cardio week, with what was done or skipped here shown at once (until a snapshot made after it arrives).
  var cardio: CardioSnapshot? {
    guard var c = snapshot?.cardio else { return nil }
    let gen = snapshot?.generatedDate ?? .distantPast
    for e in cardioLocal.entries where e.at > gen {
      if let i = c.days.firstIndex(where: { $0.session?.key == e.key }) { c.days[i].status = e.status }
    }
    return c
  }

  /// The Watch did (or skipped) a session: the plan shows it now, and the phone is told.
  func markCardio(key: String, status: String, now: Date = Date()) {
    cardioLocal.entries.removeAll { $0.key == key }
    cardioLocal.entries.append(.init(key: key, status: status, at: now))
    Disk.save(cardioLocal, Disk.cardioLocal)
    objectWillChange.send()
  }

  func skipCardio(key: String) {
    markCardio(key: key, status: "skipped")
    send(id: "skip-\(key)-\(Int(Date().timeIntervalSince1970))", json: Wire.cardioSkipJSON(key: key))
  }

  var routines: [RoutineSpec] { (snapshot?.strength.routines ?? []).sorted { $0.order < $1.order } }

  private func adopt(_ data: Data) {
    do {
      let s = try Snapshot.decode(data)
      // An older snapshot (delivered late or out of order) never replaces a newer one.
      if let cur = snapshot, s.seq < cur.seq, s.generatedAt <= cur.generatedAt { return }
      Disk.write(data, Disk.snapshot)
      DispatchQueue.main.async {
        self.snapshot = s
        self.snapshotReceivedAt = Date()
        self.newerSchemaSeen = false
      }
    } catch Snapshot.DecodeError.newerSchema {
      DispatchQueue.main.async { self.newerSchemaSeen = true }
    } catch {}
  }

  /// After a workout of [routineId] the next routine in the list is "next up", even before the phone has heard about the workout.
  func advanceNext(after routineId: Int, now: Date = Date()) {
    let list = routines
    guard !list.isEmpty else { return }
    let i = list.firstIndex { $0.id == routineId } ?? -1
    let next = list[(i + 1) % list.count].id
    localNext = LocalNext(routineId: next, at: now)
    Disk.save(localNext, Disk.localNext)
    objectWillChange.send()
  }

  // MARK: sending

  private func outboxItems() -> [OutboxItem] { Disk.load([OutboxItem].self, Disk.outbox) ?? [] }

  /// Queues a result (or a discard) for the phone, keeps it in the outbox, and hands it to the system's reliable queue.
  func send(id: String, json: String) {
    var items = outboxItems().filter { $0.id != id }
    items.append(OutboxItem(id: id, json: json, createdAt: Date()))
    Disk.save(items, Disk.outbox)
    transfer(items.last!)
  }

  private func transfer(_ item: OutboxItem) {
    guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
    WCSession.default.transferUserInfo(["id": item.id, "json": item.json])
    if WCSession.default.isReachable { WCSession.default.sendMessage(["id": item.id, "json": item.json], replyHandler: nil, errorHandler: nil) }
  }

  /// At activation and whenever the phone comes back: everything still in the outbox goes again (the phone drops duplicates). Items older than
  /// three days are dropped; by then the phone has had every chance.
  func resendOutbox() {
    let cutoff = Date().addingTimeInterval(-3 * 86400)
    let items = outboxItems().filter { $0.createdAt > cutoff }
    Disk.save(items, Disk.outbox)
    for i in items { transfer(i) }
  }

  func sendLive(_ json: String) {
    guard WCSession.isSupported(), WCSession.default.activationState == .activated, WCSession.default.isReachable else { return }
    WCSession.default.sendMessage(["live": json], replyHandler: nil, errorHandler: nil)
  }

  // MARK: WCSessionDelegate

  func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
    DispatchQueue.main.async { self.reachable = session.isReachable }
    if activationState == .activated {
      if let ctx = session.receivedApplicationContext["snapshot"] as? Data { adopt(ctx) }
      resendOutbox()
    }
  }

  func sessionReachabilityDidChange(_ session: WCSession) {
    DispatchQueue.main.async {
      self.reachable = session.isReachable
      if session.isReachable { self.onReachable?() }
    }
    if session.isReachable { resendOutbox() }
  }

  func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
    if let d = applicationContext["snapshot"] as? Data { adopt(d) }
  }

  func session(_ session: WCSession, didReceive file: WCSessionFile) {
    if let d = try? Data(contentsOf: file.fileURL) { adopt(d) }
  }
}
