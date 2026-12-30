import Foundation
import simd

typealias V3 = SIMD3<Float>
let up = V3(0, 1, 0), right = V3(1, 0, 0), forward = V3(0, 0, 1)
func rad(_ d: Float) -> Float { d * .pi / 180 }
func mix(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
func mix(_ a: V3, _ b: V3, _ t: Float) -> V3 { a + (b - a) * t }
func ease(_ t: Float) -> Float { t * t * (3 - 2 * t) }
extension V3 {
  var unit: V3 { let l = simd_length(self); return l < 1e-7 ? self : self / l }
  /// Without its part along `n` (a unit vector).
  func off(_ n: V3) -> V3 { self - n * simd_dot(self, n) }
}
typealias Rot = simd_float3x3
extension simd_float3x3 {
  static let none = matrix_identity_float3x3
  /// About the left–right axis: positive leans forward.
  static func lean(_ deg: Float) -> Rot { about(right, deg) }
  static func about(_ n: V3, _ deg: Float) -> Rot { Rot(simd_quatf(angle: rad(deg), axis: n)) }
  /// Takes the pair (d0, h0) to (d1, h1): the direction exactly, the other as well as it can.
  static func match(_ d0: V3, _ h0: V3, _ d1: V3, _ h1: V3) -> Rot {
    func frame(_ d: V3, _ h: V3) -> Rot { let p = d.unit, q = h.off(p).unit; return Rot(p, q, simd_cross(p, q)) }
    return frame(d1, h1) * frame(d0, h0).transpose
  }
}
