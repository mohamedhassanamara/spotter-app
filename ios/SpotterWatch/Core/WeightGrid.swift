import Foundation

/// The weights that exist for an exercise in your gym (plates, dumbbells, the machine's stack). The Digital Crown moves along it.
public struct WeightGrid: Equatable {
  public let values: [Double]
  public let max: Double?

  public init(_ spec: GridSpec) { self.init(values: spec.values, max: spec.max) }
  public init(values: [Double], max: Double? = nil) {
    var v = Array(Set(values)).sorted()
    if let m = max { v = v.filter { $0 <= m + 1e-9 } }
    self.values = v
    self.max = max
  }

  /// Used when the phone sent no weights: any 2.5 step.
  public static let fallback = WeightGrid(values: (0...160).map { Double($0) * 2.5 })

  public var isEmpty: Bool { values.isEmpty }

  /// Nearest available weight (ties go down).
  public func snap(_ w: Double) -> Double {
    guard !values.isEmpty else { return w }
    var best = values[0]
    for v in values where abs(v - w) < abs(best - w) - 1e-9 { best = v }
    return best
  }

  /// [w] moved by [steps] positions on the grid (negative = lighter), clamped to its ends. A weight not on the grid first snaps to it.
  public func moved(_ w: Double, by steps: Int) -> Double {
    guard !values.isEmpty else { return Swift.max(0, w + Double(steps) * 2.5) }
    let s = snap(w)
    let i = values.firstIndex { abs($0 - s) < 1e-9 } ?? 0
    return values[Swift.min(Swift.max(i + steps, 0), values.count - 1)]
  }

  /// The weight for a "drop": [percent] lighter, on the grid, never heavier than [w].
  public func dropped(_ w: Double, percent: Double = 20) -> Double {
    let target = w * (1 - percent / 100)
    guard !values.isEmpty else { return Swift.max(0, (target * 2).rounded() / 2) }
    return values.filter { $0 <= target + 1e-9 }.last ?? values.first ?? w
  }
}
