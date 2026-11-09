import Foundation

/// What the Watch says about its data: "Synced 2 h ago", and a gentle notice when the plan or the recommendation is old.
public enum SyncNotice: Equatable {
  case none, planOld(days: Int), recommendationOld(hours: Int), neverSynced
}

public enum SyncState {
  public static let planStaleDays = 7
  public static let recommendationStaleHours = 24

  public static func label(snapshotAt: Date?, now: Date) -> String {
    guard let at = snapshotAt else { return "Not synced yet" }
    let m = Int(now.timeIntervalSince(at) / 60)
    if m < 1 { return "Synced just now" }
    if m < 60 { return "Synced \(m) min ago" }
    if m < 48 * 60 { return "Synced \(m / 60) h ago" }
    return "Synced \(m / (24 * 60)) days ago"
  }

  /// [recommendationAt]: when the phone computed the readiness-based recommendation (cardio); nil when there is none.
  public static func notice(snapshotAt: Date?, recommendationAt: Date? = nil, now: Date) -> SyncNotice {
    guard let at = snapshotAt else { return .neverSynced }
    let days = Int(now.timeIntervalSince(at) / 86400)
    if days >= planStaleDays { return .planOld(days: days) }
    if let r = recommendationAt {
      let hours = Int(now.timeIntervalSince(r) / 3600)
      if hours >= recommendationStaleHours { return .recommendationOld(hours: hours) }
    }
    return .none
  }

  public static func text(_ n: SyncNotice) -> String? {
    switch n {
    case .none: return nil
    case .neverSynced: return "Open Spotter on your iPhone to sync your routines."
    case .planOld(let d): return "Your plan is \(d) days old. Open Spotter on your iPhone to refresh it."
    case .recommendationOld: return "Today's recommendation is more than a day old."
    }
  }
}
