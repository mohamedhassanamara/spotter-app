import Foundation
#if canImport(WatchCore)
import WatchCore
#endif

/// Small files in Application Support: the last snapshot, the workout in progress (written after every set), and what is waiting to be sent
/// to the phone. Every write is atomic, so a crash never leaves half a file.
enum Disk {
  static var dir: URL = {
    let d = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Spotter", isDirectory: true)
    try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
    return d
  }()

  static func url(_ name: String) -> URL { dir.appendingPathComponent(name) }

  static func write(_ data: Data, _ name: String) { try? data.write(to: url(name), options: .atomic) }
  static func read(_ name: String) -> Data? { try? Data(contentsOf: url(name)) }
  static func remove(_ name: String) { try? FileManager.default.removeItem(at: url(name)) }

  static func save<T: Encodable>(_ value: T, _ name: String) {
    if let d = try? JSONEncoder().encode(value) { write(d, name) }
  }
  static func load<T: Decodable>(_ type: T.Type, _ name: String) -> T? {
    guard let d = read(name) else { return nil }
    return try? JSONDecoder().decode(type, from: d)
  }

  static let snapshot = "snapshot.json"
  static let active = "active-session.json"
  static let outbox = "outbox.json"
  static let localNext = "local-next.json"
  static let activeCardio = "active-cardio.json"
  static let pendingCardio = "pending-cardio-result.json"
  static let cardioLocal = "cardio-local.json"
}

/// A finished workout waiting to be delivered to the phone (re-sent at launch until the phone has it; it merges idempotently).
struct OutboxItem: Codable, Equatable {
  var id: String
  var json: String
  var createdAt: Date
}

/// "I did Push A, so Pull A is next", kept until the phone's own pointer has caught up (a snapshot generated after [at]).
struct LocalNext: Codable, Equatable {
  var routineId: Int
  var at: Date
}

/// What the Watch did to the plan before the phone has heard of it ("done" or "skipped"), shown until a newer snapshot arrives.
struct CardioLocalState: Codable, Equatable {
  struct Entry: Codable, Equatable { var key: String; var status: String; var at: Date }
  var entries: [Entry] = []
}

/// A finished cardio workout waiting for its rating (so a crash at the rating screen still sends the session).
struct PendingCardio: Codable, Equatable {
  var uuid: String
  var key: String
  var json: String
}
