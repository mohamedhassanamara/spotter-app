import Foundation

/// The workout's heart rate as it comes in: the live graph, the average and highest, the time in each zone, and the short version for the iPhone.
public struct HeartLog: Codable, Equatable, Sendable {
  public struct Sample: Codable, Equatable, Sendable {
    public var t: Double
    public var bpm: Double
    public init(t: Double, bpm: Double) { self.t = t; self.bpm = bpm }
  }

  public private(set) var samples: [Sample] = []
  public private(set) var zoneSeconds = [0.0, 0, 0, 0, 0]
  /// A longer silence than this is a gap: it counts for no zone.
  public static let gap = 20.0

  public init() {}

  public var latest: Double? { samples.last?.bpm }
  public var highest: Double? { samples.map { $0.bpm }.max() }
  public var average: Double? { samples.isEmpty ? nil : samples.reduce(0) { $0 + $1.bpm } / Double(samples.count) }
  public var first: Date? { samples.first.map { Date(timeIntervalSince1970: $0.t) } }

  public mutating func add(_ bpm: Double, at date: Date, zones: [Int]) {
    let t = date.timeIntervalSince1970
    guard bpm > 20, bpm < 260, samples.last.map({ t > $0.t }) ?? true else { return }
    if let before = samples.last, t - before.t <= Self.gap, let z = Self.zone(before.bpm, zones) { zoneSeconds[z - 1] += t - before.t }
    samples.append(Sample(t: t, bpm: bpm))
  }

  /// 1–5, or nil below zone 1 and without zones.
  public static func zone(_ bpm: Double, _ zones: [Int]) -> Int? {
    guard zones.count == 5, let i = zones.lastIndex(where: { bpm >= Double($0) }) else { return nil }
    return i + 1
  }

  /// Where a graph starts: the first reading, or [window] seconds back when that is later.
  public func graphStart(window: Double = 1200, now: Date) -> Date {
    Date(timeIntervalSince1970: Swift.max(samples.first?.t ?? 0, now.timeIntervalSince1970 - window))
  }

  /// The heart rate in [count] even steps between two moments; 0 where nothing was measured.
  public func steps(from: Date, to: Date, count: Int = 90) -> [Int] {
    let a = from.timeIntervalSince1970, span = to.timeIntervalSince1970 - a
    guard span > 0, count > 0, !samples.isEmpty else { return [] }
    let n = Swift.min(count, Swift.max(2, Int(span / 5)))
    var sum = [Double](repeating: 0, count: n), hits = [Int](repeating: 0, count: n)
    for s in samples {
      let i = Swift.min(n - 1, Int((s.t - a) / span * Double(n)))
      if i >= 0 { sum[i] += s.bpm; hits[i] += 1 }
    }
    return (0..<n).map { hits[$0] == 0 ? 0 : Int((sum[$0] / Double(hits[$0])).rounded()) }
  }
}

/// Battery saving in a workout. It is on exactly while a workout runs and either the setting or the Watch's own Low Power Mode asks for it; there
/// is nothing to switch back afterwards because it is worked out, never stored.
public struct BatterySaver: Equatable, Sendable {
  public var wanted: Bool
  public var lowPower: Bool
  public var inWorkout: Bool
  public init(wanted: Bool, lowPower: Bool, inWorkout: Bool) { self.wanted = wanted; self.lowPower = lowPower; self.inWorkout = inWorkout }

  public var isOn: Bool { inWorkout && (wanted || lowPower) }
  /// Seconds between two heart-rate messages to the iPhone.
  public var beatEvery: Double { isOn ? 60 : 10 }
  /// Is it time to tell the iPhone? [since]: seconds after the last message; [fresh]: a reading it has not heard of. In cardio the iPhone shows the
  /// heart rate to run by, so every reading goes out as it comes, battery saver or not, and a sign of life in between.
  public func beatDue(cardio: Bool, since: Double, fresh: Bool) -> Bool {
    cardio ? (fresh && since >= Self.cardioGap) || since >= Self.cardioAlive : since >= beatEvery
  }
  static let cardioGap = 0.8, cardioAlive = 5.0
  public var showsGraph: Bool { !isOn }
  public var animates: Bool { !isOn }
}
