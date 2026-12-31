import Foundation
import simd

/// The figure's bones, in the order body.bin has them, then what the equipment hangs on.
enum Bone {
  static let pelvis = 0, spine = 1, chest = 2, neck = 3, head = 4
  static func clavicle(_ s: Int) -> Int { 5 + s * 7 }
  static func upperArm(_ s: Int) -> Int { 6 + s * 7 }
  static func forearm(_ s: Int) -> Int { 7 + s * 7 }
  static func hand(_ s: Int) -> Int { 8 + s * 7 }
  static func thigh(_ s: Int) -> Int { 9 + s * 7 }
  static func shin(_ s: Int) -> Int { 10 + s * 7 }
  static func foot(_ s: Int) -> Int { 11 + s * 7 }
  /// Not bones: where a bar lies in the hand, further along it to the thumb, and out of the palm.
  static func grip(_ s: Int) -> Int { 19 + s * 3 }
  static func axis(_ s: Int) -> Int { 20 + s * 3 }
  static func palm(_ s: Int) -> Int { 21 + s * 3 }
  static let bar = 25, world = 26, total = 29
  static func held(_ s: Int) -> Int { 27 + s }
}

struct Vertex { var p: V3, n: V3, rest: V3, tag: Int, core: Float, shade: Float, bone: SIMD3<Int>, weight: V3
  /// Where on the body it is, when it no longer hangs on that bone.
  var from: SIMD3<Int>? }
struct Mesh { var v: [Vertex] = [], t: [SIMD3<UInt32>] = [] }

/// 1 unit = 0.9 m: the figure is 1.80 m and 2 units tall; the floor is at -1.
let floorY: Float = -1, ankleY: Float = -0.92

func loadBody(_ path: String) throws -> (Mesh, [V3]) {
  let d = [UInt8](try Data(contentsOf: URL(fileURLWithPath: path)))
  func u32(_ o: Int) -> Int { Int(d[o]) | Int(d[o + 1]) << 8 | Int(d[o + 2]) << 16 | Int(d[o + 3]) << 24 }
  func i16(_ o: Int) -> Float { Float(Int16(bitPattern: UInt16(d[o]) | UInt16(d[o + 1]) << 8)) / 16000 }
  func i8(_ o: Int) -> Float { Float(Int8(bitPattern: d[o])) / 127 }
  guard d.count > 16, Array(d[0..<4]) == Array("S3D2".utf8) else { throw Problem("\(path) is not a body") }
  let nv = u32(4), nt = u32(8), nb = u32(12), p = 16, n = p + nv * 6, shade = n + nv * 3, tag = shade + nv, core = tag + nv, bi = core + nv, bw = bi + nv * 3
  var m = Mesh()
  for i in 0..<nv {
    let q = V3(i16(p + i * 6), i16(p + i * 6 + 2), i16(p + i * 6 + 4))
    m.v.append(Vertex(p: q, n: V3(i8(n + i * 3), i8(n + i * 3 + 1), i8(n + i * 3 + 2)).unit, rest: q, tag: Int(d[tag + i]), core: Float(d[core + i]) / 255, shade: Float(d[shade + i]) / 255,
                      bone: SIMD3(Int(d[bi + i * 3]), Int(d[bi + i * 3 + 1]), Int(d[bi + i * 3 + 2])), weight: V3(Float(d[bw + i * 3]), Float(d[bw + i * 3 + 1]), Float(d[bw + i * 3 + 2])) / 255))
  }
  var o = bw + nv * 3; if o % 2 == 1 { o += 1 }
  for i in 0..<nt { let k = o + i * 6; m.t.append(SIMD3(UInt32(d[k]) | UInt32(d[k + 1]) << 8, UInt32(d[k + 2]) | UInt32(d[k + 3]) << 8, UInt32(d[k + 4]) | UInt32(d[k + 5]) << 8)) }
  o += nt * 6
  func f32(_ o: Int) -> Float { Float(bitPattern: UInt32(u32(o))) }
  var rest = (0..<nb).map { V3(f32(o + $0 * 13 + 1), f32(o + $0 * 13 + 5), f32(o + $0 * 13 + 9)) }
  train(&m)
  closeHands(&m, &rest)
  return (m, rest)
}

/// Builds the figure up: every muscle grows by its own amount, and the skin between them is smoothed, so it gets bigger but not carved.
private func train(_ m: inout Mesh) {
  // As in muscleNames; the waist stays as it is, so the back and shoulders look wide.
  let grow: [Float] = [0.026, 0.028, 0.015, 0.024, 0.018, 0.012, 0.022, 0.008, 0.008, 0.002, -0.003, 0.024, 0.034, 0.024, 0.020, 0.010, 0.034, 0.014, 0.030, 0.004]
  var place: [SIMD3<Int32>: Int] = [:], at: [Int] = [], count = 0
  for v in m.v { let q = v.p * 16000, k = SIMD3(Int32(q.x), Int32(q.y), Int32(q.z)); if let i = place[k] { at.append(i) } else { place[k] = count; at.append(count); count += 1 } }
  var near = [Set<Int>](repeating: [], count: count)
  for f in m.t { let a = at[Int(f.x)], b = at[Int(f.y)], c = at[Int(f.z)]; near[a].formUnion([b, c]); near[b].formUnion([a, c]); near[c].formUnion([a, b]) }
  func normals() -> [V3] {
    var n = [V3](repeating: .zero, count: count)
    for f in m.t { let g = simd_cross(m.v[Int(f.y)].p - m.v[Int(f.x)].p, m.v[Int(f.z)].p - m.v[Int(f.x)].p); for i in [f.x, f.y, f.z] { n[at[Int(i)]] += g } }
    return n.map(\.unit)
  }
  let list = near.map { $0.sorted() }, before = normals(); var by = [Float](repeating: 0, count: count), dir = before
  for (i, v) in m.v.enumerated() {
    let neck = simd_smoothstep(0.62, 0.68, v.p.y) * (1 - simd_smoothstep(0.74, 0.79, v.p.y)) * (abs(v.p.x) < 0.12 ? 1 : 0)
    by[at[i]] = max(v.tag < 20 ? grow[v.tag] * (0.45 + 0.55 * v.core) : 0, neck * 0.012)
    if v.tag == 10 { by[at[i]] = grow[10] }
  }
  for _ in 0..<5 { let old = by; for i in by.indices where !list[i].isEmpty { by[i] = old[i] * 0.5 + 0.5 * list[i].reduce(0) { $0 + old[$1] } / Float(list[i].count) } }
  for _ in 0..<4 { let old = dir; for i in dir.indices where !list[i].isEmpty { dir[i] = list[i].reduce(old[i]) { $0 + old[$1] }.unit } }
  // Which way round the triangles go is up to the file: the skin's own normals say what is outside.
  let turn: Float = m.v.indices.reduce(Float(0)) { $0 + simd_dot(before[at[$1]], m.v[$1].n) } < 0 ? -1 : 1
  for i in m.v.indices { m.v[i].p += dir[at[i]] * turn * by[at[i]] }
  let after = normals()
  for i in m.v.indices where abs(by[at[i]]) > 0.0005 { m.v[i].n = (after[at[i]] * turn).unit }
}

/// The figure's fists come with the thumb sticking up and the bar on the finger tips: this puts the bar inside the fist and the thumb over it.
private func closeHands(_ m: inout Mesh, _ rest: inout [V3]) {
  for s in 0..<2 {
    let g = rest[Bone.grip(s)], a = (rest[Bone.axis(s)] - g).unit, p = (rest[Bone.palm(s)] - g).unit; var f = simd_cross(a, p); if simd_dot(f, g - rest[Bone.hand(s)]) < 0 { f = -f }
    for i in m.v.indices where m.v[i].bone.x == Bone.hand(s) {
      let q = m.v[i].p - g, y = simd_dot(q, f), k = simd_smoothstep(-0.060, -0.015, y) * simd_smoothstep(0.021, 0.031, simd_dot(q, p)); if k <= 0 { continue }
      let hinge = g + p * 0.036 - f * 0.050, axis = simd_cross(f, -p).unit, r = Rot.about(axis, 24 * k), from = m.v[i].p - hinge, along = a * simd_dot(from, a)
      m.v[i].p = hinge + along + r * (from - along); m.v[i].n = r * m.v[i].n
    }
    for b in [Bone.grip(s), Bone.axis(s), Bone.palm(s)] { rest[b] += p * 0.002 - f * 0.021 }
  }
}

/// Something that is not the figure: where it is follows from where the figure is.
struct Part { let place: (Rig) -> (Rot, V3) }

/// Turns a moment of an exercise into the place of every bone. What holds the body up decides where it is: the feet, a bench, the
/// hands on a bar. Knees, elbows and wrists follow.
final class Rig {
  let rest: [V3], ex: Exercise
  private(set) var turn = [Rot](repeating: .none, count: Bone.total), at = [V3](repeating: .zero, count: Bone.total)
  /// How far a hand or a foot is from where it should be because the limb is too short.
  private(set) var short: Float = 0
  /// What the arms are said to do can't be done in this body position.
  private(set) var trouble: String?
  var parts: [Part] = [] { didSet { let n = Bone.total + parts.count; while turn.count < n { turn.append(.none); at.append(.zero) } } }

  private let la: Float, lf: Float, lt: Float, ls: Float, hips0: V3
  /// The height of the bar one hangs from, and the spots where hands and feet are on the floor.
  private(set) var barY: Float = 0
  private var planted: (hand: V3, foot: V3)?
  /// Hands that stay where they were in the first position.
  private var fixed: [(Rot, V3)?] = [nil, nil]
  private var feet0: V3?
  /// The moment that is shown, and how far apart the hands are in it.
  private(set) var now: Float = 0
  private var width: Float = 1
  /// Someone who helps: their own rig and mesh, and where they stand.
  var partner: (rig: Rig, mesh: Mesh, turn: Rot, at: V3)?

  init(_ rest: [V3], _ ex: Exercise) {
    self.rest = rest; self.ex = ex
    la = simd_length(rest[Bone.forearm(0)] - rest[Bone.upperArm(0)]); lf = simd_length(rest[Bone.hand(0)] - rest[Bone.forearm(0)])
    lt = simd_length(rest[Bone.shin(0)] - rest[Bone.thigh(0)]); ls = simd_length(rest[Bone.foot(0)] - rest[Bone.shin(0)]); hips0 = (rest[Bone.thigh(0)] + rest[Bone.thigh(1)]) / 2
    if [.hanging, .dips].contains(ex.body) {
      var low: Float = 9; for t in ex.moments { solve(t); for b in [Bone.foot(0), Bone.foot(1), Bone.shin(0), Bone.shin(1), Bone.pelvis] { low = min(low, at[b].y - (b == 0 ? 0.15 : 0)) } }
      barY = floorY + (ex.item == .rope ? 0.40 : 0.26) - low
    } else if ex.body == .upsideDown { barY = floorY + (ex.handsHeight ?? 0) + 0.05 }
    if ex.moves == .feet, [.seated, .lying].contains(ex.body) { var d = V3.zero; for t in [0, ex.last] { solve(t); for s in 0..<2 where ex.positions[0].legs[s].hips != nil { d += (at[Bone.foot(s)] - at[Bone.thigh(s)]).unit } }; d.x = 0; if simd_length(d) > 0.1 { push = d.unit } }
    solve(0)
  }

  static let benchTop = floorY + 0.5
  /// The feet hang free under the seat of a leg extension.
  var top: Float { floorY + (ex.seat ?? ex.on.height) + (ex.body == .seated && ex.on == .seat && ex.moves == .shins ? 0.10 : 0) }
  /// Which way the feet push the plate of a leg press: they stay flat on it.
  private var push: V3?
  var shoulderHalf: Float { rest[Bone.upperArm(0)].x }
  var hips: V3 { (at[Bone.thigh(0)] + at[Bone.thigh(1)]) / 2 }

  private func put(_ b: Int, _ r: Rot, _ to: V3) { turn[b] = r; at[b] = to }
  func skin(_ b: Int, _ p: V3) -> V3 { at[b] + turn[b] * (p - (b < 25 ? rest[b] : .zero)) }

  private func bend(_ root: V3, _ end: V3, _ a: Float, _ b: Float, _ pole: V3, strict: Bool = true) -> V3 {
    let d = end - root, l = simd_length(d), reach = min(max(l, abs(a - b) + 1e-4), (a + b) * 0.9995)
    if strict { short = max(short, abs(l - reach)) }
    let n = d.unit, k = (a * a + reach * reach - b * b) / (2 * reach)
    return root + n * k + pole.off(n).unit * sqrt(max(0, a * a - k * k))
  }
  private func side(_ s: Int) -> Float { s == 0 ? 1 : -1 }
  private func mirror(_ v: V3, _ s: Int) -> V3 { V3(v.x * side(s), v.y, v.z) }

  // ---- the trunk ----
  private struct Trunk {
    var rp: Rot, rs: Rot, rc: Rot, rn: Rot, rh: Rot, line: Rot, up1: V3, up2: V3
    func turned(_ r: Rot) -> Trunk { Trunk(rp: r * rp, rs: r * rs, rc: r * rc, rn: r * rn, rh: r * rh, line: r * line, up1: r * up1, up2: r * up2) }
  }
  private func trunk(_ pitch: Float, _ p: Position) -> Trunk {
    // A straight back is not a plank: a little hollow in the small of it, the chest up.
    var pelvis = pitch, spine = pitch, chest = pitch, head = pitch
    if [.lying, .seated].contains(ex.body), let g = ex.bench { let arch = 1 - max(0, g) / 90; pelvis += 8 * arch; spine += 4 * arch; chest -= 8 * arch; head = pitch + 2 }
    else if [.standing, .kneeling, .oneKnee, .seated].contains(ex.body) { pelvis = pitch + 2; spine = pitch * 1.02 + 2; chest = pitch * 0.92 + 2; head = pitch > 20 ? pitch * 0.35 : pitch }
    // Lying, the hips curl up first; the shoulders and the head stay on the floor.
    if ex.body == .lying, p.lean < 0 { let flat = pitch - p.lean; spine = flat + p.lean * 0.6; chest = flat + min(0, p.lean + 45) * 0.8; head = flat }
    if ex.body == .bridge { head = -90 + max(0, pitch + 90) }
    spine += p.round * 0.5; chest += p.round; head += p.round * (head == pitch ? 1.05 : 1) + p.nod
    func r(_ a: Float, _ tw: Float, _ b: Float) -> Rot { let q = Rot.lean(a); return tw == 0 && b == 0 ? q : q * Rot.about(up, tw) * Rot.about(forward, -b) }
    let rp = r(pelvis, 0, 0), rs = r(spine, p.twist * 0.4, p.bend * 0.5), rc = r(chest, p.twist, p.bend), rh = r(head, p.twist * 0.6, p.bend + p.tilt), rn = r((chest + head) / 2, p.twist * 0.8, p.bend + p.tilt / 2)
    let up1 = rp * (rest[Bone.spine] - hips0), up2 = up1 + rs * (rest[Bone.chest] - rest[Bone.spine])
    return Trunk(rp: rp, rs: rs, rc: rc, rn: rn, rh: rh, line: Rot.lean(pitch), up1: up1, up2: up2)
  }

  // ---- an arm in the air, as the document says it, seen from the chest ----
  private struct Reach { var upper: V3, fore: V3, palm: V3, thumb: V3, point: V3, shoulder: V3, elbow: V3, wrist: V3, grip: V3, shrug: Float }
  private func arm(_ s: Int, _ a: Arm) -> Reach {
    let raise = rad(a.raise), sd = rad(a.side), el = rad(a.elbows)
    // The shoulder blade follows an arm that goes up, unless it is held against a bench.
    let pressed = ex.body == .lying || (ex.bench.map { $0 < 45 } ?? false), follow: Float = pressed ? 0 : max(0, a.raise - 30) * 0.13, shrug = a.shrug + follow
    let upper = V3(sin(raise) * sin(sd), -cos(raise), sin(raise) * cos(sd)); var point = a.point.off(upper); if simd_length(point) < 0.05 { point = (-forward).off(upper) }; if simd_length(point) < 0.05 { point = right.off(upper) }; point = point.unit
    let fore = upper * cos(el) - point * sin(el); var palm = a.palms.off(fore); if simd_length(palm) < 0.05 { palm = (-right).off(fore) }; if simd_length(palm) < 0.05 { palm = (-up).off(fore) }; palm = palm.unit
    var thumb = simd_cross(palm, fore); if a.tilt != 0 { thumb = thumb * cos(rad(a.tilt)) - fore * sin(rad(a.tilt)) }; if a.wrist != 0 { palm = palm * cos(rad(a.wrist)) - fore * sin(rad(a.wrist)) }
    let r = Rot.about(forward, shrug), shoulder = rest[Bone.clavicle(0)] - rest[Bone.chest] + r * (rest[Bone.upperArm(0)] - rest[Bone.clavicle(0)]), elbow = shoulder + upper * la, wrist = elbow + fore * lf
    let hold = Rot.match(rest[Bone.axis(0)] - rest[Bone.grip(0)], rest[Bone.palm(0)] - rest[Bone.grip(0)], thumb, palm), grip = wrist + hold * (rest[Bone.grip(0)] - rest[Bone.hand(0)])
    func m(_ v: V3) -> V3 { mirror(v, s) }
    return Reach(upper: m(upper), fore: m(fore), palm: m(palm), thumb: m(thumb), point: m(point), shoulder: m(shoulder), elbow: m(elbow), wrist: m(wrist), grip: m(grip), shrug: shrug)
  }

  // ---- a leg in the air, seen from the hip ----
  private struct Kick { var knee: V3, ankle: V3, pole: V3, shin: V3 }
  private func leg(_ s: Int, _ l: Leg) -> Kick {
    let h = rad(l.hips ?? 0), k = rad(l.knees), t0 = V3(0, -cos(h), sin(h)), a = Rot.about(simd_cross(t0, right).unit, l.side), t = a * t0, o = Rot.about(t, -l.out)
    let shin = o * a * V3(0, -cos(h - k), sin(h - k)), pole = o * a * V3(0, sin(h - k / 2), cos(h - k / 2))
    return Kick(knee: mirror(t * lt, s), ankle: mirror(t * lt + shin * ls, s), pole: mirror(pole, s), shin: mirror(shin, s))
  }

  /// How far the hands are from the middle, when that is not up to the arms: on a bar, on the floor, on one small thing.
  private var half: Float? {
    if ex.barOn == .feet { return nil }
    if [.hanging, .dips, .upsideDown, .handsFeet, .handsKnees].contains(ex.body), !ex.item.isShared || ex.body != .handsFeet { return shoulderHalf * width }
    guard ex.hands == .both else { return nil }
    if ex.item.isBar || ex.item == .cable && [.bar, .lat, .ez].contains(ex.handle) { return shoulderHalf * width }
    switch ex.item {
    case .dumbbell: return 0.05
    case .kettlebell: return 0.055
    case .plate: return 0.19
    case .medicineBall: return 0.15
    case .landmine: return ex.handle == .lat ? shoulderHalf * width : ex.handle == .close ? 0.07 : 0.045
    case .bigBall: return 0.29
    case .cable where ex.handle == .rope && spread: return shoulderHalf * width
    case .hammer: return 0.1
    case .cable where ex.handle == .close || ex.handle == .rope, .band where ex.handle == .close: return ex.handle == .close ? 0.07 : 0.085
    default: return nil
    }
  }
  /// On these both hands lie along it, whatever the palms do.
  private var lies: Bool { ex.item == .landmine && ex.handle == .lat || ex.item.isBar && ex.barOn != .feet && ex.item != .towel && ex.item != .tricepsBar || ex.item == .cable && [.bar, .lat, .ez].contains(ex.handle) || ex.body == .hanging && ![.rings, .straps, .rope].contains(ex.item) && !besides }
  private var besides: Bool { ex.body == .hanging && abs(ex.positions[0].arms[0].palms.x) > 0.8 }
  /// The two ends of a rope, pulled apart or crossed as the document says.
  private var spread: Bool { ex.spread || ex.positions.contains { $0.grip != nil } }
  private var barFree: Bool { [.hanging, .dips, .upsideDown, .handsFeet, .handsKnees].contains(ex.body) }

  /// Turns `f` (which grows or falls with the angle) to zero, as near as possible to `like`.
  private func level(_ like: Float, _ f: (Float) -> Float) -> Float {
    var best: Float?, a: Float = -60, least: (Float, Float) = (like, 9)
    while a < 180 {
      let x = f(a), y = f(a + 4); if abs(x) < least.1 { least = (a, abs(x)) }
      if x * y <= 0 { var lo = a, hi = a + 4; for _ in 0..<24 { let m = (lo + hi) / 2; if f(m) * x > 0 { lo = m } else { hi = m } }; if best == nil || abs(lo - like) < abs(best! - like) { best = lo } }
      a += 4
    }
    if best == nil, least.1 > 0.03 { trouble = "hands and feet can't both touch what they rest on (\(Int(least.1 * 90)) cm apart): change \"arms raised\", \"elbows bent\", \"hips bent\", \"hands on\" or \"feet on\"" }
    return best ?? least.0
  }

  func solve(_ t: Float) {
    short = 0; trouble = nil
    let p = ex.at(t), g = ex.bench, solving = t, H = top; now = t; width = p.grip ?? ex.grip
    var tr: Trunk, hips = V3.zero
    let reach = [arm(0, p.arms[0]), arm(1, p.arms[1])]
    var ankle = [V3.zero, .zero], pole = [V3.zero, .zero], foot = [Rot.none, .none], held: [V3?] = [nil, nil], wristAt: [V3?] = [nil, nil], elbowAt: [V3?] = [nil, nil]
    let hipX = rest[Bone.thigh(0)].x

    // Where both hands are, from the hips. On a bar that is as far apart as the grip says, and nearer when the arms are too short for it.
    func together(_ tr: Trunk) -> (mid: V3, along: V3) {
      let along = (tr.rc * right).unit; var mid = (reach[0].grip + reach[1].grip) / 2; if ex.hands != .both, !barFree { mid = reach[ex.hands == .left ? 0 : 1].grip }
      if let half { for s in 0..<2 { let w = mid + V3(half * side(s), 0, 0) - reach[s].grip + reach[s].wrist, d = w - reach[s].shoulder, l = simd_length(d), most = (la + lf) * 0.998
        if l > most { let q = V3(0, d.y, d.z), n = simd_length(q); if n > 1e-4, abs(d.x) < most { mid -= q * (1 - sqrt(most * most - d.x * d.x) / n) } } } }
      return (tr.up2 + tr.rc * mid, along)
    }
    // A foot in the air.
    var toes: [Float] = [0, 0]
    func kick(_ s: Int, _ l: Leg, _ line: Rot, _ rp: Rot) {
      let point = l.toes ?? ([.hanging, .faceDown, .dips, .hipPad, .upsideDown].contains(ex.body) ? 35 : 12)
      func toe(_ line: Rot, _ k: Kick) -> Float { let sh = (line * k.shin).unit; return (line * k.ankle).y + (Rot.match(up, forward, -sh, (line * k.pole).off(sh)) * Rot.lean(point) * V3(0, -0.075, 0.17)).y }
      var l = l, k = leg(s, l); let hip = hips + rp * (rest[Bone.thigh(s)] - hips0), fold = ![.hanging, .dips, .upsideDown, .hipPad].contains(ex.body)
      // A leg that would go through the floor bends its knee a little more, or a little less: whichever is nearer.
      let deepest = floorY - (ex.body == .seated ? 0.05 : 0.01)
      func clear(_ k: Kick) -> Bool { hip.y + min((line * k.ankle).y - 0.05, toe(line, k)) > deepest || hip.y + (line * k.knee).y < floorY }
      if fold, !clear(k) { for d in stride(from: Float(3), through: 120, by: 3) { if let q = [l.knees + d, l.knees - d].filter({ $0 >= 0 && $0 <= 150 }).map({ q -> (Float, Kick) in var c = l; c.knees = q; return (q, leg(s, c)) }).first(where: { clear($0.1) }) { l.knees = q.0; k = q.1; break } } }
      let sh = (line * k.shin).unit; toes[s] = hip.y + toe(line, k)
      ankle[s] = hip + line * k.ankle; pole[s] = line * k.pole
      foot[s] = Rot.match(up, forward, -sh, pole[s].off(sh)) * Rot.lean(point)
      if let push, l.toes == nil { foot[s] = Rot.match(up, forward, -push, pole[s].off(push)) }
    }
    // A foot on something, its heel up or down.
    func stand(_ s: Int, _ x: Float, _ y: Float, _ z: Float, _ heels: Float, _ l: Leg) {
      let a = V3(x + l.foot.x, ankleY + y + l.foot.y, z + l.foot.z), heel = max(heels, l.heels), ball = heel < 0 ? V3(a.x, a.y - 0.06, a.z - 0.06) : V3(a.x, a.y - 0.06, a.z + 0.17)
      if l.lift > 0 { let h = V3(a.x, a.y - 0.08, a.z - 0.075), r = Rot.lean(-l.lift); ankle[s] = mirror(h + r * (a - h), s); foot[s] = Rot.about(up, ex.toesOut * side(s)) * r; return }
      ankle[s] = mirror(heel == 0 ? a : ball + Rot.lean(heel) * (a - ball), s); foot[s] = Rot.about(up, ex.toesOut * side(s)) * Rot.lean(heel)
    }
    func outward(_ l: Leg, _ v: V3) -> V3 { l.out == 0 ? v : Rot.about(up, l.out) * v }
    func far(_ knees: Float) -> Float { let k = rad(knees); return sqrt(lt * lt + ls * ls + 2 * lt * ls * cos(k)) * 0.9995 }

    switch ex.body {
    case .standing:
      tr = trunk(p.lean, p)
      let onFeet = (0..<2).filter { p.legs[$0].hips == nil }, stanceX = shoulderHalf * ex.stance
      if onFeet.isEmpty { hips = V3(p.shift, 2, 0.03); for s in 0..<2 { kick(s, p.legs[s], tr.line, tr.rp) }; let d = min(ankle[0].y - 0.08, ankle[1].y - 0.08, toes[0], toes[1]) - floorY - p.jump; hips.y -= d; for s in 0..<2 { ankle[s].y -= d }; break }
      // The foot in front carries the lunge; behind, the heel comes up by itself.
      let lead = onFeet.max { (p.legs[$0].foot.z, -p.legs[$0].foot.x) < (p.legs[$1].foot.z, -p.legs[$1].foot.x) }!, gap = onFeet.count == 2 ? p.legs[lead].foot.z - p.legs[1 - lead].foot.z : 0
      for s in onFeet {
        var heels: Float = 0; if s != lead, gap > 0.3 { heels = mix(20, 58, min(1, p.legs[lead].knees / 90)); if p.legs[s].foot.y > 0.25 { heels = 100 } }
        stand(s, onFeet.count == 1 ? stanceX * 0.55 : stanceX, ex.feetHeight, -0.055, heels, p.legs[s])
      }
      let l = p.legs[lead], mids = onFeet.map { s -> Float in let z = p.legs[s].foot.z; return p.legs[s].heels > 0 && gap <= 0.3 && !ex.extras.contains(.ballBehind) ? mix(0.03, 0.115, min(1, p.legs[s].heels / 15)) + z : 0.03 + z }
      // On a wall or in a machine the body stays where it is when the feet go forward.
      let leaning = ex.item == .machine || ex.extras.contains(.wallBehind) || ex.extras.contains(.wallFront) || ex.extras.contains(.squatStand)
      let mid = mids.reduce(0, +) / Float(mids.count) - (leaning || ex.item == .smith ? onFeet.reduce(Float(0)) { $0 + p.legs[$1].foot.z } / Float(onFeet.count) : 0) + p.push, d = far(l.knees)
      hips = V3(onFeet.count == 1 ? ankle[lead].x * 0.75 : (ankle[0].x + ankle[1].x) / 2 + p.shift, 0, mid)
      let c = together(tr).mid, sh = tr.up2 + tr.rc * reach[0].shoulder, onBack = tr.up2 + tr.rc * (V3(0, 0.672, -0.158) - rest[Bone.chest])
      // Nobody falls over: the hips go back or forward until the weight is over the middle of the feet.
      for _ in 0..<60 {
        func high(_ s: Int, _ d: Float) -> Float { let dx = ankle[s].x - hips.x - hipX * side(s), dz = ankle[s].z - hips.z; return ankle[s].y + sqrt(max(0.0001, d * d - dx * dx - dz * dz)) }
        hips.y = high(lead, d); for s in onFeet where s != lead { hips.y = min(hips.y, high(s, far(0))) }
        if leaning { break }
        let knee = bend(V3(hips.x + hipX * side(lead), hips.y, hips.z), ankle[lead], lt, ls, V3(0.3 * side(lead), 0, 1), strict: false)
        var z: Float
        if ex.barOn == .back { z = hips.z + onBack.z } else {
          z = 0.58 * (hips.z + sh.z * 0.5) + 0.10 * (hips.z + sh.z * 1.25) + 0.20 * (hips.z + knee.z) / 2 + 0.12 * knee.z
          if ex.item.isBar || ex.item == .trapBar, ex.barOn == .hands { z = z * 0.55 + (hips.z + c.z) * 0.45 }
        }
        hips.z -= (z - mid) * 0.7
      }
      for s in 0..<2 { if onFeet.contains(s) { pole[s] = mirror(outward(p.legs[s], V3(mix(0.12, 0.42, min(1, p.legs[s].knees / 100)), 0, 1)), s) } else { kick(s, p.legs[s], tr.line, tr.rp) } }
      hips.y += p.jump; for s in 0..<2 { ankle[s].y += p.jump; if p.jump > 0.05 { foot[s] = foot[s] * Rot.lean(30) } }

    case .kneeling, .oneKnee:
      tr = trunk(p.lean, p)
      // Down on the right knee, the left foot in front, unless the document moves another foot.
      let ahead: Int? = ex.body == .kneeling ? (0..<2).first { p.legs[$0].moved && p.legs[$0].foot.z > 0.2 } : p.legs[1].moved && p.legs[1].foot.z > 0.2 ? 1 : 0, down = ahead == 0 ? 1 : 0, y = H + 0.075
      let q = rad(90 - p.legs[down].knees); hips = V3(p.shift, y + lt * cos(q), lt * sin(q))
      for s in 0..<2 {
        if p.legs[s].hips != nil { kick(s, p.legs[s], tr.line, tr.rp); continue }
        if s == ahead { var l = p.legs[s]; if l.foot.z < 0.2 { l.foot.z = 0.5 }; stand(s, shoulderHalf * 0.75, 0, -0.055, 0, l); pole[s] = mirror(V3(0.1, 0.3, 1), s); continue }
        let knee = V3(shoulderHalf * max(0.55, ex.stance * 0.8) * side(s), y, 0)
        ankle[s] = V3(knee.x, H + 0.07, knee.z - ls * 0.998); pole[s] = V3(0, -0.4, 1); foot[s] = Rot.lean(165)
      }

    case .seated, .lying:
      let lying = ex.body == .lying, a = g ?? (lying ? 0 : 90), pitch = a - 90 + (lying ? max(-120, p.lean) : p.lean), low = ex.on == .floor || ex.on == .roller, k = max(0, a) / 90
      tr = trunk(pitch, p)
      hips = V3(p.shift, H + mix(0.105, 0.118, k), low ? 0 : mix(0.06, -0.02, k))
      if lying, p.lean < 0 { var q = p; q.lean = 0; let flat = trunk(a - 90, q); hips += flat.up2 - tr.up2 }   // the hips come up, the shoulders stay
      if lying, ex.on == .ball { hips.y -= 0.02 }
      let z0 = low ? nil : ex.on == .rowSeat ? 0.66 : Optional(mix(0.42, 0.40, k))
      if ex.on == .rowSeat, p.legs[0].hips == nil { let d = far(p.legs[0].knees), dy = hips.y - (floorY + 0.24); hips.z = 0.66 - sqrt(max(0.01, d * d - dy * dy)) }
      for s in 0..<2 {
        guard p.legs[s].hips == nil else { kick(s, p.legs[s], !lying ? .none : p.lean > 0 ? .lean(a - 90) : tr.line, tr.rp); continue }   // seated: 90 is a level thigh, however far one leans
        let d = far(p.legs[s].knees), dy = hips.y - ankleY - ex.feetHeight
        stand(s, shoulderHalf * ex.stance, ex.on == .rowSeat ? 0.16 : ex.feetHeight, z0 ?? hips.z + sqrt(max(0.0025, d * d - dy * dy)), ex.on == .rowSeat ? -35 : low && p.legs[s].knees < 45 ? -35 : 0, p.legs[s])
        pole[s] = mirror(outward(p.legs[s], V3(0.2, 1, 0.5)), s)
      }

    case .bridge:
      let shoulderY = H + (ex.on == .ball ? 0.06 : 0.095), line = rest[Bone.upperArm(0)] - hips0, l = line.y, y = min(floorY + (p.height ?? 0.3), H + (ex.on == .floor ? 0.40 : 0.16))
      let sine = min(0.95, max(-0.95, (y - shoulderY) / l)), pitch = -90 - asin(sine) * 180 / .pi
      tr = trunk(pitch, p); hips = V3(p.shift, shoulderY + l * sine, -l + l * cos(asin(sine)))
      for s in 0..<2 {
        if p.legs[s].hips != nil { kick(s, p.legs[s], tr.line, tr.rp); continue }
        stand(s, shoulderHalf * max(0.7, ex.stance), ex.feetHeight, ex.on == .floor ? 0.38 : 0.47, 0, p.legs[s]); pole[s] = mirror(outward(p.legs[s], V3(0.12, 1, 0.5)), s)
      }

    case .faceDown:
      let a = g ?? 0; tr = trunk(90 - a - p.lean, p)
      if a > 14 { let n = V3(0, cos(rad(a)), -sin(rad(a))), d = V3(0, sin(rad(a)), cos(rad(a))); hips = V3(p.shift, H + 0.02, 0.12) + n * 0.125 + d * 0.10 }
      else { hips = V3(p.shift, H + (ex.on == .ball ? 0.09 : 0.115), ex.on == .floor ? 0 : 0.1) }
      for s in 0..<2 {
        if p.legs[s].hips == nil, a > 14 || ex.on == .ball {
          let dy = hips.y - floorY - 0.17, d = min(far(p.legs[s].knees), 9); stand(s, shoulderHalf * ex.stance, 0, hips.z - sqrt(max(0.0025, d * d - dy * dy)) - 0.10, 55, p.legs[s]); pole[s] = mirror(V3(0.1, -0.5, 1), s)
        } else { kick(s, p.legs[s], Rot.lean(90 - a), tr.rp) }
      }

    case .side:
      // The lower shoulder lies on the floor, so the trunk goes up a little to the head.
      let m: Float = ex.rightDown ? 1 : -1
      if let a = g {
        // With one side on a slanted pad, straight down to the feet on the floor.
        let r = Rot.about(forward, (90 - a) * m); tr = trunk(p.lean, p).turned(r); hips = V3(0, floorY + 0.11 + far(0) * sin(rad(a)) + shoulderHalf * 0.6 * cos(rad(a)), 0)
        for s in 0..<2 { kick(s, p.legs[s], r * Rot.lean(p.lean), tr.rp) }; break
      }
      tr = trunk(p.lean, p).turned(.about(forward, 80 * m)); hips = V3(0, H + 0.19, 0); for s in 0..<2 { kick(s, p.legs[s], Rot.about(forward, 90 * m) * Rot.lean(p.lean), tr.rp) }

    case .hipPad:
      let r = 90 - ex.padAngle; tr = trunk(r + p.lean, p); hips = V3(0, floorY + mix(1.12, 1.0, ex.padAngle / 45), 0)
      for s in 0..<2 { kick(s, p.legs[s], Rot.lean(r), tr.rp); if p.legs[s].toes == nil { let k = (Rot.lean(r) * leg(s, p.legs[s]).shin).unit; foot[s] = Rot.match(up, forward, -k, pole[s].off(k)) } }

    case .sidePlank:
      let d = ex.rightDown ? 1 : 0, sign: Float = ex.rightDown ? 1 : -1, flat = trunk(p.lean, p), sh = flat.up2 + flat.rc * reach[d].shoulder, onTop = ex.extras.contains(.topFoot), b = onTop ? 1 - d : d, legs = leg(b, p.legs[b])
      let hip = flat.rp * (rest[Bone.thigh(b)] - hips0), foot0 = p.legs[b].knees > 60 ? hip + flat.line * legs.knee : hip + flat.line * legs.ankle, y0: Float = onTop ? 0.565 : p.legs[b].knees > 60 ? 0.075 : 0.07 + ex.feetHeight
      let tall = (ex.forearms ? la + 0.05 : (la + lf) * 0.99 + 0.05) + (ex.handsHeight ?? 0)
      let a = level(72) { x in let r = Rot.about(forward, x * sign); return (r * sh).y - (r * foot0).y - tall + y0 }
      let r = Rot.about(forward, a * sign); tr = flat.turned(r); hips = V3(0, floorY + y0 - (r * foot0).y, 0)
      for s in 0..<2 { kick(s, p.legs[s], tr.line, tr.rp) }
      let S = hips + r * sh
      if ex.forearms { elbowAt[d] = V3(S.x, floorY + 0.05 + (ex.handsHeight ?? 0), S.z); wristAt[d] = elbowAt[d]! + V3(0, 0, lf) } else { wristAt[d] = V3(S.x, floorY + 0.05 + (ex.handsHeight ?? 0), S.z) }

    case .handsFeet, .handsKnees:
      let flat = trunk(0, p), sign: Float = ex.faceUp ? -1 : 1, onKnees = ex.body == .handsKnees, bearing = (0..<2).filter { k in ex.positions.allSatisfy { $0.legs[k].hips == ex.positions[0].legs[k].hips } }
      // The leg that does the same all the time is the one that stands.
      let s0 = bearing.first ?? 0, k = leg(s0, p.legs[s0]), low = flat.rp * (rest[Bone.thigh(s0)] - hips0) + flat.line * (onKnees ? k.knee : k.ankle)
      let flatFoot = ex.faceUp && p.legs[s0].knees > 45, footY = floorY + ex.feetHeight + (onKnees ? 0.075 : ex.faceUp ? 0.09 : 0.225)
      let hung = [.rings, .straps].contains(ex.item) && ex.handle != .ankle
      let w = (0..<2).filter { k in ex.positions.allSatisfy { $0.arms[k].spot == .free } }, hs = w.first { s in ex.positions.allSatisfy { $0.arms[s].raise == ex.positions[0].arms[s].raise } } ?? w.first ?? 0
      let onBar = ex.faceUp && ex.handsHeight != nil && ![.bench, .box, .roller].contains(ex.handsOn) || hung || ex.faceUp && (ex.handsHeight ?? 0) > 0.7
      let handY = floorY + (ex.handsHeight ?? (hung ? 1.0 : 0)) + (onBar ? 0 : [.dumbbells, .kettlebells].contains(ex.item) ? 0.13 : ex.item == .barbells ? 0.2 : ex.item == .wheel ? 0.1 : 0.05) + p.arms[hs].up
      let sh = flat.up2 + flat.rc * reach[hs].shoulder, hand = ex.forearms ? flat.up2 + flat.rc * reach[hs].elbow : onBar || ex.item == .wheel ? together(flat).mid : flat.up2 + flat.rc * reach[hs].wrist
      let slides = p.slide || ex.item == .wheel; var a: Float
      if let fix = planted, t > 0, !slides {
        // Hands and feet stay where they were; the bend of the elbows brings the shoulders down.
        let dx = ex.forearms ? 0 : shoulderHalf * width - abs(sh.x), el = rad(p.arms[hs].elbows), r2 = ex.forearms ? la * la : la * la + lf * lf + 2 * la * lf * cos(el), r = sqrt(max(0.01, r2 - dx * dx)) * 0.999
        let v = V3(0, sh.y - low.y, sh.z - low.z), D = simd_length(v), F = V3(0, fix.foot.y, fix.foot.z), W = V3(0, handY, fix.hand.z), e = simd_length(W - F), x = min(D, max(-D, (D * D - r * r + e * e) / (2 * e))), n = (W - F).unit, h = sqrt(max(0, D * D - x * x))
        var q = V3(0, -n.z, n.y); if onBar ? q.y > 0 : q.y < 0 { q = -q }
        let S = n * x + q * h, a1 = atan2(S.z, S.y) - atan2(v.z, v.y); a = a1 * 180 / .pi
        tr = flat.turned(.lean(a)); hips = F - Rot.lean(a) * V3(0, low.y, low.z)
        for s in 0..<2 { held[s] = nil; wristAt[s] = V3(shoulderHalf * width * side(s), W.y, W.z) }
        if ex.forearms { for s in 0..<2 { elbowAt[s] = V3(shoulderHalf * side(s), W.y, W.z) } }
      } else {
        a = sign * level(ex.faceUp ? 70 : handY > floorY + 0.9 ? 25 : 78) { x in let r = Rot.lean(x * sign); return (r * hand).y - (r * low).y - (handY - footY) }
        let r = Rot.lean(a), foot = planted?.foot.z ?? 0; tr = flat.turned(r); hips = V3(0, footY - (r * low).y, foot - (r * low).z)
        let W = hips + r * hand; if planted == nil || t == 0 { planted = (V3(0, handY, W.z), V3(0, footY, foot)) }
        for s in 0..<2 { wristAt[s] = V3(shoulderHalf * width * side(s), handY, W.z) }; if ex.forearms { for s in 0..<2 { elbowAt[s] = V3(shoulderHalf * side(s), handY, W.z) } }
      }
      if ex.forearms { for s in 0..<2 { wristAt[s] = elbowAt[s]! + V3(-0.25 * lf * side(s), 0, lf * 0.96) } }
      for s in 0..<2 where s != hs { wristAt[s]?.y += p.arms[s].up - p.arms[hs].up }
      if onBar || ex.item == .wheel || [.dumbbells, .kettlebells, .barbells].contains(ex.item) { for s in 0..<2 { held[s] = wristAt[s]; wristAt[s] = nil } }
      for s in 0..<2 where p.arms[s].spot != .free || !w.contains(s) && w.count == 1 { wristAt[s] = nil; held[s] = nil; elbowAt[s] = nil }
      // An arm that moves by itself while the other one holds.
      for s in 0..<2 where s != hs { let q = ex.positions.map { $0.arms[s] }, o = ex.positions.map { $0.arms[hs] }; if zip(q, o).contains(where: { abs($0.raise - $1.raise) > 1 || abs($0.elbows - $1.elbows) > 1 }), abs(p.arms[s].raise - p.arms[hs].raise) > 1 || abs(p.arms[s].elbows - p.arms[hs].elbows) > 1 { wristAt[s] = nil; held[s] = nil; elbowAt[s] = nil } }
      for s in 0..<2 {
        kick(s, p.legs[s], tr.line, tr.rp); guard p.legs[s].hips == p.legs[s0].hips && p.legs[s].knees == p.legs[s0].knees && p.legs[s].side == 0 || s == s0 else { continue }
        if onKnees { let knee = hips + tr.rp * (rest[Bone.thigh(s)] - hips0) + tr.line * leg(s, p.legs[s]).knee, up_ = p.legs[s].knees > 100 ? rad(p.legs[s].knees - 90) : 0.0; ankle[s] = knee + V3(0, ls * sin(up_), -ls * cos(up_)) * 0.998; pole[s] = V3(0, -1, 0.4); foot[s] = Rot.lean(165) }
        else { foot[s] = Rot.lean(ex.faceUp ? (flatFoot ? 0 : -50) : 66) }
      }

    case .hanging, .dips, .upsideDown:
      tr = trunk(p.lean + (ex.body == .upsideDown ? 180 : 0), p)
      let hold = (0..<2).filter { p.arms[$0].spot == .free && (ex.hands == .both || ex.hands($0) || ex.body == .upsideDown) }, c = together(tr).mid
      var rel = tr.up2 + tr.rc * (ex.forearms ? (reach[0].elbow + reach[1].elbow) / 2 : ex.body == .upsideDown ? (reach[0].wrist + reach[1].wrist) / 2 : hold.count == 1 ? reach[hold[0]].grip : reach[0].grip * 0.5 + reach[1].grip * 0.5); rel.x = 0
      if !ex.forearms, ex.body != .upsideDown, hold.count == 2 { rel = c; rel.x = 0 }
      if ex.item.upright { let s = p.arms[0].up > p.arms[1].up ? 0 : 1; rel = tr.up2 + tr.rc * reach[s].grip; rel.x = 0; rel.y -= p.arms[s].up }
      hips = V3(0, barY, 0) - rel; if hold.count == 1 { hips.x = 0 }
      for s in hold {
        if ex.item.upright { held[s] = V3(0, barY + p.arms[s].up, 0); continue }
        let x = shoulderHalf * width * side(s)
        if ex.forearms { elbowAt[s] = V3(shoulderHalf * 1.1 * side(s), barY, 0); wristAt[s] = elbowAt[s]! + V3(0, 0.0, lf) } else if ex.body == .upsideDown { wristAt[s] = V3(x, barY, 0) } else { held[s] = V3(hold.count == 1 ? x * 0.4 : x, barY, 0) }
      }
      for s in 0..<2 { kick(s, p.legs[s], tr.line, tr.rp) }

    case .flag:
      // Sideways on an upright pole: the left hand above, the right one below, the body out to the left. "lean" is how far it hangs down.
      tr = trunk(0, p).turned(.about(forward, 90 - p.lean)); let mid = tr.up2 + tr.rc * ((reach[0].shoulder + reach[1].shoulder) / 2), y = floorY + 1.30
      hips = V3(0.50, y, 0) - mid; for s in 0..<2 { held[s] = V3(0, y + (s == 0 ? 0.50 : -0.42), 0); kick(s, p.legs[s], tr.line, tr.rp) }
    }

    put(Bone.pelvis, tr.rp, hips + tr.rp * (rest[Bone.pelvis] - hips0)); put(Bone.spine, tr.rs, hips + tr.up1); put(Bone.chest, tr.rc, hips + tr.up2)
    let rc = tr.rc, neck = at[Bone.chest] + rc * (rest[Bone.neck] - rest[Bone.chest])
    put(Bone.neck, tr.rn, neck); put(Bone.head, tr.rh, neck + tr.rn * (rest[Bone.head] - rest[Bone.neck])); put(Bone.world, .none, .zero)

    for s in 0..<2 {
      let hip = hips + tr.rp * (rest[Bone.thigh(s)] - hips0), t0 = rest[Bone.shin(s)] - rest[Bone.thigh(s)], t1 = rest[Bone.foot(s)] - rest[Bone.shin(s)]
      let knee = bend(hip, ankle[s], lt, ls, pole[s], strict: p.legs[s].hips == nil && ![.handsFeet, .handsKnees, .faceDown, .lying, .seated].contains(ex.body)), hinge = simd_cross(pole[s], ankle[s] - hip), hinge0 = simd_cross(forward, rest[Bone.foot(s)] - rest[Bone.thigh(s)])
      let end = simd_distance(ankle[s], knee) > ls * 1.01 ? knee + (ankle[s] - knee).unit * ls : ankle[s]
      put(Bone.thigh(s), .match(t0, hinge0, knee - hip, hinge), hip); put(Bone.shin(s), .match(t1, hinge0, end - knee, hinge), knee); put(Bone.foot(s), foot[s], end)
    }

    // The bar, or the one thing both hands hold.
    let both = together(tr); var bar = hips + both.mid, along = both.along
    if let a = held[0], let b = held[1] { bar = (a + b) / 2; along = right }
    let onChest = { (q: V3) in self.at[Bone.chest] + rc * (q - self.rest[Bone.chest]) }
    switch ex.barOn {
    case .hands: break
    case .back: bar = onChest(ex.extras.contains(.lowBar) ? V3(0, 0.612, -0.182) : V3(0, 0.672, -0.158))
    case .front: bar = onChest(V3(0, 0.625, 0.125))
    case .hips: bar = hips + tr.rp * V3(0, 0.05, 0.145)
    case .thighs: bar = (at[Bone.shin(0)] + at[Bone.shin(1)]) / 2 + V3(0, 0.10, -0.06)
    case .feet: bar = [0, 1].reduce(V3.zero) { $0 + at[Bone.foot($1)] + turn[Bone.foot($1)] * V3(0, -0.097, 0.03) } / 2; along = right
    case .between:
      // One hand in front of the body, the other behind it: as low as the arms are long.
      along = forward; let h = shoulderHalf * width; var y: Float = 9
      for s in 0..<2 { let q = hips + tr.up2 + rc * reach[s].shoulder, dz = q.z - hips.z - h * side(s), L = (la + lf) * 0.97 - 0.09; y = min(y, q.y - sqrt(max(0.01, L * L - q.x * q.x - dz * dz))) }
      bar = V3(hips.x, y, hips.z)
    case .elbows: bar = hips + tr.up2 + rc * ((reach[0].elbow + reach[1].elbow) / 2 + (reach[0].fore + reach[1].fore) * 0.03 + V3(0, 0.05, 0.03))
    }
    put(Bone.bar, .match(right, up, along, rc * up), bar)

    for s in 0..<2 {
      let a = p.arms[s], r = reach[s], m = side(s), rcl = rc * Rot.about(forward, r.shrug * m), cl = onChest(rest[Bone.clavicle(s)]); put(Bone.clavicle(s), rcl, cl)
      let sh = cl + rcl * (rest[Bone.upperArm(s)] - rest[Bone.clavicle(s)])
      let g0 = rest[Bone.grip(s)], ax = rest[Bone.axis(s)] - g0, pl = rest[Bone.palm(s)] - g0, f0 = rest[Bone.hand(s)] - rest[Bone.forearm(s)], h_ = half
      var hand: Rot, pole = rc * r.point, wrist: V3, strict = true, resting: (V3, V3)?   // resting: where the fingers and the palm of an open hand point
      if a.spot != .free {
        strict = false; let out = V3(m, 0, 0)
        switch a.spot {
        case .hips: wrist = hips + tr.rp * V3(0.205 * m, 0.13, -0.01); pole = rc * V3(m, 0, -0.5); resting = (tr.rp * V3(-0.5 * m, -0.5, 0.5), tr.rp * -out)
        case .head: wrist = at[Bone.head] + tr.rh * V3(0.135 * m, 0.075, -0.075); pole = rc * V3(m, 0.1, a.point.z < -0.9 ? 0 : a.point.z * 0.5); resting = (tr.rh * V3(-m, 0.25, -0.35), tr.rh * V3(-0.2 * m, 0, 1))
        case .chest: wrist = onChest(V3(-0.02 * m, 0.46 + 0.02 * m, 0.175)); pole = rc * V3(m, -0.7, 0); resting = (rc * V3(-m, 0.5, 0), rc * -forward)
        case .shoulders: wrist = onChest(V3(-0.07 * m, 0.55, 0.17 + 0.03 * m)); pole = rc * V3(0.3 * m, -0.3, 1); resting = (rc * V3(-m, 0.5, 0), rc * -forward)
        case .knees: let k = at[Bone.shin(s)], th = (k - at[Bone.thigh(s)]).unit; wrist = k - th * 0.13 + self.pole(s) * 0.09; pole = V3(m, -0.2, -0.4); resting = (th, -self.pole(s))
        case .thigh: let k = at[Bone.shin(s)], th = (k - at[Bone.thigh(s)]).unit; wrist = k - th * 0.10 + self.pole(s) * 0.095 - th * 0.02; pole = rc * r.point; resting = (V3(0, -1, 0).off(th), -self.pole(s))
        case .back: wrist = hips + tr.rp * V3(0.05 * m, 0.16, -0.155); pole = rc * V3(m, 0, -0.6); resting = (tr.rp * -out, tr.rp * forward)
        default:
          let y = floorY + (a.spot == .bench ? ex.on == .floor ? 0.5 : ex.on.height : 0) + 0.03, flat = V3((rc * up).x, 0, (rc * up).z), way = simd_length(flat) > 0.3 ? flat.unit : forward
          wrist = V3(sh.x, y, sh.z) + (rc * V3(0.05 * m, 0, 0)); let d = sh.y - y; if d > (la + lf) * 1.05 { trouble = "a hand can't reach the \(a.spot == .bench ? "bench" : "floor") by \(Int((d - (la + lf)) * 90) + 1) cm: lean more" }
          pole = rc * r.point; resting = (way, -up)
        }
        hand = .match(f0, pl, resting!.0, resting!.1)
      } else if ex.handsStay, t > 0, let f = fixed[s] {
        (hand, wrist) = f; strict = false; if simd_distance(sh, wrist) > (la + lf) * 1.03 { trouble = "a hand can't stay where it was: \(Int((simd_distance(sh, wrist) - la - lf) * 90)) cm too far" }
      } else if let w = wristAt[s] {
        wrist = w; let d = rc * up, h = V3(d.x, 0, d.z), way = ex.body == .upsideDown ? -(rc * forward) : ex.faceUp || simd_length(h) < 0.35 ? (ex.faceUp ? -h.unit : forward) : h.unit, wall = ex.extras.contains(.wallFront) && (ex.handsHeight ?? 0) > 0.8
        resting = wall ? (up, forward) : ex.forearms ? (elbowAt[s].map { (w - $0).unit } ?? way, ex.body == .dips ? -right * m : -up) : (V3(way.x, 0, way.z).unit, -up)
        hand = .match(f0, pl, resting!.0, resting!.1); if ex.body == .handsKnees || ex.body == .handsFeet { strict = false }
      } else {
        var th = rc * r.thumb; let pa = rc * r.palm, mine = ex.hands == .both || ex.hands(s) || barFree
        var to = hips + tr.up2 + rc * r.grip
        if let h = held[s] { to = h; if ex.item.upright { th = up } else if ex.item == .barbells { th = forward } else if lies { th = right * (r.thumb.x < 0 ? -1 : 1) } } else if mine, ex.hands == .both, let h = h_, !barFree {
          if lies { th = along * (r.thumb.x < 0 ? -1 : 1) }
          to = bar + along * (h * m)
          if ex.barOn == .front { th = along * -m; pole = rc * V3(0.15 * m, -0.1, 1) }
        }
        hand = .match(ax, pl, th, pa)
        if ex.item.isBar, ex.barOn == .back { hand = .match(ax, pl, along * -m, rc.columns.2 + V3(0, 0.1, 0)); pole = V3(0.15 * m, -1, -0.8) }
        if ex.item.isBar, ex.barOn == .front { hand = .match(ax, pl, along * m, rc * V3(0, 0.75, -0.65)) }
        if ex.barOn == .elbows { to = hips + tr.up2 + rc * r.grip; hand = .match(ax, pl, rc * r.thumb, pa) }
        wrist = to - hand * (g0 - rest[Bone.hand(s)])
        if ex.handsStay, ex.extras.contains(.wallFront) { hand = .match(f0, pl, up + V3(-0.15 * m, 0, 0), forward) }
        if ex.barOn == .thighs || ex.barOn == .hips || [.handsFeet, .handsKnees].contains(ex.body) { strict = false }
      }
      var elbow = bend(sh, wrist, la, lf, pole, strict: strict); if let e = elbowAt[s] { elbow = sh + (e - sh).unit * la }
      // Hands close together pull the elbows into the ribs: they go around them instead.
      if h_ != nil, resting == nil, elbowAt[s] == nil {
        func sunk(_ e: V3) -> Bool { let q = rc.transpose * (e - sh); return q.x * m < 0.060 && q.y < -0.10 && abs(q.z) < 0.17 }
        var k: Float = 0; while sunk(elbow), k < 4 { k += 0.1; elbow = bend(sh, wrist, la, lf, pole.unit + rc * V3(m * k, 0, 0), strict: strict) }
      }
      let u0 = rest[Bone.forearm(s)] - rest[Bone.upperArm(s)], reached = elbow + (wrist - elbow).unit * lf; if resting != nil || !strict { wrist = reached }
      let whole = rest[Bone.hand(s)] - rest[Bone.upperArm(s)], h0 = simd_cross(u0.off(whole.unit), whole); var h1 = simd_cross(pole, wrist - sh); let bent = simd_cross(elbow - sh, wrist - elbow); if simd_length(bent) > 0.05 { h1 = simd_dot(bent, h1) < 0 && elbowAt[s] == nil ? h1 : bent }
      put(Bone.upperArm(s), .match(u0, h0, elbow - sh, h1), sh)
      let f = Rot.match(f0, h0, wrist - elbow, h1), line = (wrist - elbow).unit
      // The forearm turns with the hand, as the two bones in it do.
      let now = h1.off(line).unit, turned = (hand * (f.transpose * now)).off(line).unit
      let twist = atan2(simd_dot(simd_cross(now, turned), line), simd_dot(now, turned)) * 180 / .pi
      put(Bone.forearm(s), Rot.about(line, twist * 0.55) * f, elbow); put(Bone.hand(s), hand, wrist)
      if t == 0 { fixed[s] = (hand, wrist) }
      put(Bone.held(s), .match(right, up, hand * ax, hand * pl), wrist + hand * (g0 - rest[Bone.hand(s)]))
      // In open fingers the weight has rolled down to their tips.
      if a.open, [.dumbbell, .dumbbells, .barbell, .ezBar].contains(ex.item) { let off = hand * (f0.unit * 0.055 + pl.unit * 0.012); at[Bone.held(s)] += off; if ex.item.isBar { at[Bone.bar] += off / 2 } }
    }
    // The whole body turned or moved, or moved so that its feet are where they were.
    var by = p.moved
    if ex.feetStay { let f = (at[Bone.foot(0)] + at[Bone.foot(1)]) / 2; if solving == 0 { feet0 = f }; if let feet0 { by += V3(0, 0, feet0.z - f.z) } }
    if by != .zero || p.turned != 0 {
      let r = Rot.about(up, p.turned), c = [.handsFeet, .handsKnees].contains(ex.body) ? V3(0, 0, planted?.foot.z ?? 0) : .zero
      for b in 0..<Bone.total where b != Bone.world { turn[b] = r * turn[b]; at[b] = c + r * (at[b] - c) + by }
    }
    for (i, q) in parts.enumerated() { let (r, a) = q.place(self); put(Bone.total + i, r, a) }
  }
  /// Out of the front of the thigh.
  private func pole(_ s: Int) -> V3 { turn[Bone.thigh(s)] * forward }

  func pose(_ m: Mesh) -> [(p: V3, n: V3)] {
    let skins = m.v.count - (partner?.mesh.v.count ?? 0)
    return m.v[..<skins].map { v in
      var p = V3.zero, n = V3.zero
      for k in 0..<3 where v.weight[k] > 0 { p += skin(v.bone[k], v.p) * v.weight[k]; n += turn[v.bone[k]] * v.n * v.weight[k] }
      return (p, n.unit)
    } + (partner.map { q in q.rig.solve(now / max(1, ex.last)); return q.rig.pose(q.mesh).map { (q.turn * $0.p + q.at, q.turn * $0.n) } } ?? [])
  }
}
