import Foundation

/// The messages between the Watch and the phone: plain dictionaries (they travel through WatchConnectivity and through the mirrored
/// workout session as JSON). The Dart side is `lib/features/cardio/domain/watch_messages.dart`; keep both in step.
public enum WorkoutPhase: String, Codable, Equatable {
  case running, paused, ended, saved, discarded
}

/// Watch → phone, about once a second while a session runs, and on every change of phase or step.
public struct WatchState: Codable, Equatable {
  public var sid: String
  public var phase: WorkoutPhase
  /// Active seconds (pauses excluded).
  public var elapsed: Double
  public var stepIndex: Int
  public var hr: Double?
  /// The Watch's clock when the reading was taken (ms since 1970): the phone shows its age honestly.
  public var hrAtMs: Double?
  public var avgHr: Double?
  /// The Watch's clock when this was sent (ms since 1970).
  public var sentAtMs: Double
  public var seq: Int

  public init(sid: String, phase: WorkoutPhase, elapsed: Double, stepIndex: Int, hr: Double? = nil, hrAtMs: Double? = nil, avgHr: Double? = nil, sentAtMs: Double, seq: Int) {
    self.sid = sid
    self.phase = phase
    self.elapsed = elapsed
    self.stepIndex = stepIndex
    self.hr = hr
    self.hrAtMs = hrAtMs
    self.avgHr = avgHr
    self.sentAtMs = sentAtMs
    self.seq = seq
  }
}

/// Phone → Watch.
public enum PhoneCommand: String, Codable, Equatable {
  case pause, resume
  /// End and save to Health.
  case end
  /// End without saving.
  case discard
  /// Send the full state now (after a reconnect, or when the phone app was reopened).
  case snapshot
  /// Start mirroring (again) to the phone.
  case mirror
}

public enum Wire {
  public static func encode<T: Encodable>(_ value: T) -> [String: Any]? {
    guard let data = try? JSONEncoder().encode(value), let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
    return obj
  }

  public static func decode<T: Decodable>(_ type: T.Type, from dict: [String: Any]) -> T? {
    guard let data = try? JSONSerialization.data(withJSONObject: dict) else { return nil }
    return try? JSONDecoder().decode(type, from: data)
  }
}
