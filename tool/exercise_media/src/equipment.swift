import Foundation
import simd

/// What the equipment is made of; follows the body's tags (0 to 21).
enum Stuff { static let steel = 22, plate = 23, pad = 24, frame = 25, bell = 26, shoe = 27, sole = 28, band = 29, ball = 30, wood = 31, wall = 32, arm = 33, stack = 34, rubber = 35 }

extension Mesh {
  private mutating func add(_ p: V3, _ n: V3, _ tag: Int, _ bone: Int) -> UInt32 {
    v.append(Vertex(p: p, n: n.unit, rest: p, tag: tag, core: 0, shade: 1, bone: SIMD3(bone, 0, 0), weight: V3(1, 0, 0))); return UInt32(v.count - 1)
  }

  /// A solid turned round the left–right axis; `profile` is (x, radius) from left to right.
  mutating func turned(_ profile: [(Float, Float)], _ tag: Int, _ bone: Int, sides: Int = 48) {
    for i in 0..<profile.count - 1 {
      let (x0, r0) = profile[i], (x1, r1) = profile[i + 1], l = hypot(x1 - x0, r1 - r0)
      if l < 1e-7 { continue }
      let base = UInt32(v.count)
      for k in 0...sides {
        let a = 2 * Float.pi * Float(k) / Float(sides), c = cos(a), s = sin(a), nr = (x1 - x0) / l, n = V3(-(r1 - r0) / l, nr * c, nr * s)
        _ = add(V3(x0, r0 * c, r0 * s), n, tag, bone); _ = add(V3(x1, r1 * c, r1 * s), n, tag, bone)
      }
      for k in 0..<UInt32(sides) { let a = base + k * 2; t += [SIMD3(a, a + 2, a + 1), SIMD3(a + 1, a + 2, a + 3)] }
    }
  }

  /// A box with round edges.
  mutating func box(_ mid: V3, _ half: V3, _ tag: Int, round r: Float = 0.008, turn: Rot = .none, bone: Int = Bone.world) {
    let r = min(r, half.min()), n = 5, inner = half - V3(repeating: r)
    for axis in 0..<3 { for sign: Float in [-1, 1] {
      let u = (axis + 1) % 3, w = (axis + 2) % 3
      // The flat middle, then the rounding in `n` steps on each side.
      func line(_ h: Float) -> [(Float, Float)] { (0...n).map { (-h, -tan(Float.pi / 4 * (1 - Float($0) / Float(n)))) } + (0...n).map { (h, tan(Float.pi / 4 * Float($0) / Float(n))) } }
      let us = line(inner[u]), ws = line(inner[w]), base = UInt32(v.count), stride = UInt32(ws.count)
      for (a, da) in us { for (b, db) in ws {
        var c = V3.zero, d = V3.zero
        c[axis] = inner[axis] * sign; c[u] = a; c[w] = b; d[axis] = sign; d[u] = da; d[w] = db; d = d.unit
        _ = add(mid + turn * (c + d * r), turn * d, tag, bone)
      } }
      for i in 0..<UInt32(us.count - 1) { for j in 0..<stride - 1 { let a = base + i * stride + j; t += [SIMD3(a, a + stride, a + 1), SIMD3(a + 1, a + stride, a + stride + 1)] } }
    } }
  }

  mutating func dumbbell(_ s: Int, _ size: Float) {
    let b = Bone.held(s), head = 0.072 * size, len: Float = 0.165 + 0.02 * size, e: Float = 0.010
    turned([(-0.09, 0.0165), (-0.04, 0.0185), (0.04, 0.0185), (0.09, 0.0165)], Stuff.steel, b)
    for m: Float in [-1, 1] {
      let a: Float = 0.078, way: [(Float, Float)] = [(a, 0), (a, head - e), (a + e * 0.3, head - e * 0.3), (a + e, head), (len - e, head), (len - e * 0.3, head - e * 0.3), (len, head - e), (len, head * 0.55), (len - 0.006, head * 0.5), (len - 0.006, 0)]
      turned(m > 0 ? way : way.reversed().map { (-$0.0, $0.1) }, Stuff.bell, b)
    }
  }

  mutating func barbell(_ size: Float, _ bone: Int = Bone.bar) {
    let r: Float = 0.0155, inner: Float = 0.728, end: Float = 1.10, sleeve: Float = 0.0278, plate = 0.25 * min(size, 1), wide = 0.045 * size
    turned([(-inner, r), (inner, r)], Stuff.steel, bone)
    for m: Float in [-1, 1] {
      func way(_ l: [(Float, Float)]) -> [(Float, Float)] { m > 0 ? l : l.reversed().map { (-$0.0, $0.1) } }
      turned(way([(inner, r), (inner, 0.042), (inner + 0.03, 0.042), (inner + 0.03, sleeve)]), Stuff.steel, bone)
      let a = inner + 0.032, b = a + wide
      turned(way([(a, 0.03), (a, plate * 0.34), (a + 0.010, plate * 0.38), (a + 0.010, plate * 0.80), (a, plate * 0.84), (a, plate * 0.97), (a + 0.008, plate), (b - 0.008, plate), (b, plate * 0.97), (b, plate * 0.84), (b - 0.010, plate * 0.80), (b - 0.010, plate * 0.38), (b, plate * 0.34), (b, 0.03)]), Stuff.plate, bone, sides: 96)
      turned(way([(b, sleeve), (end - 0.004, sleeve), (end, sleeve - 0.004), (end, 0)]), Stuff.steel, bone)
    }
  }

  /// A trainer over the foot, lofted from heel to toe in the figure's standing pose.
  mutating func shoe(_ s: Int, _ rest: V3) {
    let rows = 40, sides = 40, back: Float = -0.130, front: Float = 0.196
    func table(_ t: [(Float, Float)], _ z: Float) -> Float { for i in 1..<t.count where z <= t[i].0 { return mix(t[i - 1].1, t[i].1, ease((z - t[i - 1].0) / (t[i].0 - t[i - 1].0))) }; return t.last!.1 }
    func ring(_ i: Int, _ grow: Float) -> (z: Float, x: Float, w: Float, h: Float) {
      let k = Float(i) / Float(rows), z = back - grow + (front - back + 2 * grow) * (1 - cos(k * .pi)) / 2, round = sqrt(max(0, 1 - pow(max(0, (z - 0.10) / (front + grow - 0.10)), 2.4))) * sqrt(max(0, 1 - pow(max(0, (-0.085 - z) / (-0.085 - back + grow)), 2.4)))
      return (z, table([(-0.13, 0.182), (0.02, 0.182), (0.10, 0.180), (0.2, 0.170)], z), (table([(-0.13, 0.040), (-0.02, 0.042), (0.09, 0.056), (0.2, 0.052)], z) + grow) * round,
              table([(-0.13, 0.128), (-0.02, 0.134), (0.015, 0.118), (0.09, 0.076), (0.2, 0.050)], z) * mix(0.55, 1, round))
    }
    for part in 0..<2 {
      let base = UInt32(v.count), n = sides + 1, m: Float = s == 0 ? 1 : -1; var g: [V3] = []
      for i in 0...rows { let r = ring(i, part == 0 ? 0 : 0.004); for j in 0...sides {
        let a = Float(j) / Float(sides) * 2 * .pi, c = cos(a), d = sin(a), e: Float = part == 0 ? 0.72 : 0.35, hi = part == 0 ? r.h : 0.026
        func p(_ q: Float) -> Float { (q < 0 ? -1 : 1) * pow(abs(q), e) }
        g.append(V3((r.x + p(c) * r.w) * m, floorY + hi / 2 + p(d) * hi / 2, r.z))
      } }
      for i in 0...rows { for j in 0...sides {
        let up = g[min(i + 1, rows) * n + j] - g[max(i - 1, 0) * n + j], around = g[i * n + (j + 1) % sides] - g[i * n + (j + sides - 1) % sides]
        var q = simd_cross(up, around) * -m; if simd_length(q) < 1e-9 { q = V3(0, 0, i == 0 ? -1 : 1) }
        let r = g[i * n + j]; if simd_dot(q, r - V3(0.180 * m, -0.965, min(max(r.z, -0.08), 0.12))) < 0 { q = -q }
        _ = add(r, q, part == 0 ? Stuff.shoe : Stuff.sole, Bone.foot(s))
      } }
      for i in 0..<UInt32(rows) { for j in 0..<UInt32(sides) { let a = base + i * UInt32(n) + j, b = a + UInt32(n); t += [SIMD3(a, b, a + 1), SIMD3(a + 1, b, b + 1)] } }
    }
  }

  mutating func ball(_ mid: V3, _ r: Float, _ tag: Int, _ bone: Int = Bone.world, half: Bool = false) {
    let n = 32; turned((0...n).map { let a = Float.pi * Float($0) / Float(n); return (-cos(a) * r, sin(a) * r) }, tag, bone, sides: 64)
    for i in v.count - n * 65 * 2..<v.count { var q = v[i].p; if half, q.y < 0 { q.y *= 0.12 }; v[i].p = q + mid; v[i].rest = v[i].p }
  }
  /// A round bar from point to point.
  mutating func tube(_ points: [V3], _ r: Float, _ tag: Int, _ bone: Int = Bone.world) {
    for i in 0..<points.count - 1 {
      let a = points[i], d = points[i + 1] - a, l = simd_length(d); if l < 1e-4 { continue }
      let from = v.count, m = Rot.match(right, up, d, abs(d.unit.y) > 0.9 ? forward : up); turned([(0, 0), (0, r), (l, r), (l, 0)], tag, bone, sides: 20)
      for k in from..<v.count { v[k].p = a + m * v[k].p; v[k].n = m * v[k].n; v[k].rest = v[k].p }
      if i > 0 { ball(a, r, tag, bone) }
    }
  }
  mutating func disc(_ r: Float, _ wide: Float, _ tag: Int, _ bone: Int, hole: Float = 0.03) {
    let h = wide / 2; turned([(-h, hole), (-h, r * 0.86), (-h + 0.006, r * 0.9), (-h, r - 0.006), (-h + 0.006, r), (h - 0.006, r), (h, r - 0.006), (h - 0.006, r * 0.9), (h, r * 0.86), (h, hole)], tag, bone, sides: 72)
  }
  /// A flat open hand in the place of the fist.
  mutating func openHand(_ s: Int, _ rest: [V3]) {
    let b = Bone.hand(s), w = rest[b], f = (w - rest[Bone.forearm(s)]).unit, p0 = rest[Bone.palm(s)] - rest[Bone.grip(s)], p = p0.off(f).unit, a = simd_cross(p, f).unit, thumb: Float = simd_dot(a, rest[Bone.axis(s)] - rest[Bone.grip(s)]) > 0 ? 1 : -1
    for i in v.indices where v[i].tag < 22 && (v[i].bone.x == b || v[i].bone.y == b && v[i].weight.y > 0.45) { let d = v[i].p - w, k = simd_dot(d, f); if k > 0.012 { v[i].p = w + f * (0.012 + (k - 0.012) * 0.12) + (d - f * k) * 0.45 } }
    let from = v.count, r = Rot(a * thumb, f, simd_cross(a * thumb, f))
    func part(_ mid: V3, _ half: V3, _ round: Float, _ turn: Rot = .none) { box(mid, half, 20, round: round, turn: turn, bone: b) }
    part(V3(0, 0.048, 0), V3(0.042, 0.055, 0.0155), 0.015)
    for (i, l) in [Float(0.040), 0.046, 0.043, 0.034].enumerated() { part(V3(0.0315 - Float(i) * 0.021, 0.098 + l * 0.8, 0), V3(0.0105, l, 0.0105), 0.0104) }
    part(V3(0.055, 0.052, 0.004), V3(0.012, 0.042, 0.012), 0.0118, Rot.about(forward, -32))
    for i in from..<v.count { v[i].p = w + r * v[i].p; v[i].n = r * v[i].n; v[i].rest = w }
  }

  /// A hand that is open in one position and closed in another: one of the two shrinks into the wrist.
  mutating func fingers(_ rig: Rig, _ s: Int) {
    let b = Bone.hand(s), rest = rig.rest, w = rest[b]; func size(_ open: Bool) -> (Rig) -> (Rot, V3) { { r in let k: Float = r.ex.at(r.now).arms[s].open == open ? 1 : 0.02, q = r.turn[b]; let m = Rot(q[0] * k, q[1] * k, q[2] * k); return (m, r.at[b] - m * w) } }
    let fist = v.indices.filter { v[$0].tag < 22 && v[$0].bone.x == b }
    part(rig, size(false)) { m, k in for i in fist where m.v[i].bone.y != Bone.forearm(s) || m.v[i].weight.y < 0.05 { m.v[i].from = m.v[i].bone; m.v[i].bone.x = k } }
    var other = Mesh(); other.openHand(s, rest)
    part(rig, size(true)) { m, k in let from = UInt32(m.v.count); m.v += other.v.map { var q = $0; q.from = q.bone; q.bone.x = k; return q }; m.t += other.t.map { $0 &+ SIMD3(repeating: from) } }
  }

  /// Something that moves with the figure: `place` says where it is, `build` draws it round the origin.
  mutating func part(_ rig: Rig, _ place: @escaping (Rig) -> (Rot, V3), _ build: (inout Mesh, Int) -> Void) { rig.parts.append(Part(place: place)); build(&self, Bone.total + rig.parts.count - 1) }
  /// A cable, a band or a lever between two points, however far apart they are.
  mutating func link(_ rig: Rig, _ r: Float, _ tag: Int, _ a: @escaping (Rig) -> V3, _ b: @escaping (Rig) -> V3) {
    part(rig, { let p = a($0), d = b($0) - p, l = max(0.001, simd_length(d)), m = Rot.match(right, up, d, abs(d.unit.y) > 0.9 ? forward : up); return (Rot(m[0] * l, m[1], m[2]), p) }) { m, bone in m.turned([(0, 0), (0, r), (1, r), (1, 0)], tag, bone, sides: 20) }
  }

  mutating func equip(_ rig: Rig) {
    let ex = rig.ex, rest = rig.rest, f = Stuff.frame, half = rig.shoulderHalf * ex.grip
    // The bare foot goes inside the shoe.
    for i in v.indices where v[i].tag < 22 && v[i].p.y < -0.885 {
      let m: Float = v[i].p.x > 0 ? 1 : -1, k = min(1, (-0.885 - v[i].p.y) / 0.03), to = V3(0.180 * m + (v[i].p.x - 0.180 * m) * 0.6, -0.965 + (v[i].p.y + 0.965) * 0.5, 0.01 + (v[i].p.z - 0.01) * 0.75)
      v[i].p = mix(v[i].p, to, k)
    }
    shoe(0, rest[Bone.foot(0)]); shoe(1, rest[Bone.foot(1)])
    // Where things are all the way through.
    func track(_ q: (Rig) -> V3) -> [V3] { ex.moments.map { rig.solve($0); return q(rig) } }
    func mid(_ l: [V3]) -> V3 { l.reduce(.zero, +) / Float(l.count) }
    func hand(_ s: Int) -> (Rig) -> V3 { { $0.at[Bone.held(s)] } }
    let twoHands: (Rig) -> V3 = { ($0.at[Bone.held(0)] + $0.at[Bone.held(1)]) / 2 }, hold: (Rig) -> V3 = ex.hands == .both ? twoHands : hand(ex.hands == .left ? 0 : 1)
    let start = track { $0.hips }[0], hands0 = track(hold)[0], used = (0..<2).filter { ex.hands($0) }
    func fore(_ r: Rig, _ s: Int) -> V3 { (r.at[Bone.hand(s)] - r.at[Bone.forearm(s)]).unit }
    func fores(_ r: Rig) -> V3 { ex.hands == .both ? (fore(r, 0) + fore(r, 1)).unit : fore(r, used[0]) }
    func post(_ x: Float, _ z: Float, _ y: Float, _ r: Float = 0.026) { beam(V3(x, y, z), V3(x, floorY + 0.03, z), r); sill(V3(x, 0, z), forward, 0.22) }

    // ---- open hands ----
    let gripping = ex.extras.contains(.fists) || ex.body == .dips && ex.forearms || ex.body == .hanging || ex.body == .flag || ex.body == .dips && !ex.forearms || ex.body == .handsFeet && ex.faceUp && (ex.handsHeight ?? 0) > 0.7
    for s in 0..<2 {
      let holds = ex.barOn != .feet && !ex.extras.contains(.cupped) && ex.item != .none && ex.item != .machine && !(ex.item == .band || ex.item == .cable) && ex.hands(s) || (ex.item == .band || ex.item == .cable) && ex.hands(s) && ![.ankle, .waist, .none, .knees, .ankles, .across].contains(ex.handle) || ex.item == .machine && ex.moves == .hands && ex.hands(s) || ex.item == .machine && ex.special?.gripped == true && ex.hands(s) || ex.barOn == .elbows, feet = [.straps, .rings].contains(ex.item) && ex.handle == .ankle
      if ex.positions.contains(where: { $0.arms[s].open }) { fingers(rig, s); continue }
      if ex.positions.contains(where: { $0.arms[s].spot != .free }) || feet || !holds && !gripping { openHand(s, rest) }
    }

    // ---- what holds the body ----
    var column: Float?
    switch ex.body {
    case .seated, .lying, .faceDown:
      switch ex.on {
      case .bench, .seat: if ex.special != .lyingSled, ex.special != .reverseHyper { column = seating(rig, machineLift(rig)) }
      case .ball: let z = mid(track { $0.hips }).z; ball(V3(0, floorY + 0.33, ex.body == .lying ? z - 0.12 : z), 0.33, Stuff.ball)
      case .halfBall: bosu(V3(0, floorY, start.z), 0.262)
      case .box: let z = start.z - 0.02; box(V3(0, floorY + ex.on.height / 2, z), V3(0.24, ex.on.height / 2, 0.22), Stuff.wood, round: 0.015)
      case .roller: let z = mid(track { ex.body == .lying ? $0.at[Bone.chest] : $0.hips }).z; let k = v.count; turned([(-0.32, 0), (-0.32, 0.08), (0.32, 0.08), (0.32, 0)], Stuff.ball, Bone.world); for i in k..<v.count { v[i].p += V3(0, floorY + 0.08, z) }
      case .rowSeat:
        // Higher than the seat itself: a step lies on it.
        let more = rig.top - floorY - ex.on.height
        part(rig, { (.none, $0.hips) }) { m, b in if more > 0.02 { m.box(V3(0, -0.105 - more / 2, 0.02), V3(0.19, more / 2, 0.19), Stuff.wood, round: 0.012, bone: b) }; m.cushion(V3(0, -0.105 - more, 0.02), 0.17, 0.18, .none, b); m.beam(V3(0, -0.18, 0.02), V3(0, -0.36, 0.02), 0.045, Stuff.frame, b) }
        beam(V3(0, floorY + 0.15, -0.55), V3(0, floorY + 0.15, 0.92), 0.034); for z: Float in [-0.48, 0.86] { beam(V3(0, floorY + 0.15, z), V3(0, floorY + 0.03, z), 0.03); sill(V3(0, 0, z), right, 0.2) }
        if ex.positions[0].legs[0].hips == nil { 
          // One plate for each foot: the cable goes between them.
          for s in 0..<2 { let x = track { $0.at[Bone.foot(s)] }[0].x; box(V3(x + (x > 0 ? 0.015 : -0.015), floorY + 0.30, 0.80), V3(0.085, 0.16, 0.015), Stuff.plate, turn: .lean(-35)); beam(V3(x, floorY + 0.20, 0.87), V3(x, floorY + 0.15, 0.87), 0.02) }; beam(V3(-0.24, floorY + 0.15, 0.87), V3(0.24, floorY + 0.15, 0.87), 0.024)  }
      case .bike:
        box(V3(0, start.y - 0.13, start.z - 0.02), V3(0.10, 0.03, 0.14), Stuff.pad, round: 0.028); tube([V3(0, start.y - 0.15, start.z - 0.02), V3(0, floorY + 0.33, 0.22)], 0.028, f)
        let c = V3(0, floorY + 0.33, 0.22), bar = V3(0, start.y + 0.12, 0.62); tube([c, V3(0, floorY + 0.36, 0.62), bar], 0.028, f); tube([V3(-0.22, bar.y, bar.z), V3(0.22, bar.y, bar.z)], 0.018, f)
        let k = v.count; disc(0.27, 0.05, Stuff.plate, Bone.world); for i in k..<v.count { v[i].p += V3(0, floorY + 0.33, 0.62) }
        for z: Float in [-0.2, 0.8] { box(V3(0, floorY + 0.02, z), V3(0.25, 0.02, 0.03), f) }; tube([V3(0, floorY + 0.04, -0.2), V3(0, floorY + 0.04, 0.8)], 0.02, f)
        for s in 0..<2 { link(rig, 0.014, f, { _ in c + V3(s == 0 ? 0.09 : -0.09, 0, 0) }, { let q = $0.at[Bone.foot(s)] + $0.turn[Bone.foot(s)] * V3(0, -0.095, 0.1); return V3(s == 0 ? 0.09 : -0.09, q.y, q.z) }) }
      case .floor, .bigBall, .weight, .board: break
      }
    case .bridge:
      let z = track { ($0.at[Bone.upperArm(0)] + $0.at[Bone.upperArm(1)]) / 2 }[0].z + 0.06
      if ex.on == .ball { ball(V3(0, floorY + 0.33, z), 0.33, Stuff.ball) } else if ex.on != .floor { benchAcross(V3(0, floorY + ex.on.height, z), 0.58) }
    case .hipPad:
      let r = Rot.lean(90 - ex.padAngle), h = start + r * V3(0, -0.10, 0.165); box(h, V3(0.21, 0.13, 0.05), Stuff.pad, round: 0.04, turn: r); tube([h + r * V3(0, 0, 0.04), V3(0, floorY + 0.03, h.z + 0.04)], 0.032, f)
      let k = track { ($0.at[Bone.foot(0)] + $0.at[Bone.foot(1)]) / 2 }[0]; if ex.positions.allSatisfy({ $0.legs[0].hips == ex.positions[0].legs[0].hips }) { roller(k + r * V3(0, 0.03, -0.10), 0.27); let q = k + r * V3(0, 0.03, -0.10); tube([V3(0, q.y, q.z), V3(0, floorY + 0.03, q.z)], 0.026, f) }
      box(V3(0, floorY + 0.03, (h.z + k.z) / 2), V3(0.035, 0.025, abs(h.z - k.z) / 2 + 0.12), f); for z in [h.z + 0.1, k.z - 0.1] { box(V3(0, floorY + 0.02, z), V3(0.28, 0.02, 0.03), f) }
    case .hanging:
      let y = rig.barY
      switch ex.item {
      case .rings, .straps, .rope, .pole: break
      default: if ex.extras.contains(.slings) { break }; tube([V3(-0.8, y, 0), V3(0.8, y, 0)], 0.0165, Stuff.steel); for x: Float in [-0.8, 0.8] { post(x, 0, y + 0.03) }
        if ex.positions[0].arms[0].palms.x < -0.8 { for m: Float in [-1, 1] { tube([V3(half * m, y, -0.12), V3(half * m, y, 0.12)], 0.0165, Stuff.steel) } }
      }
    case .dips:
      let y = rig.barY
      if ex.item == .rings || ex.item == .straps { break }
      if ex.handsOn == .bench || ex.extras.contains(.rail) { tube([V3(-0.6, y, 0), V3(0.6, y, 0)], 0.018, Stuff.steel); for x: Float in [-0.6, 0.6] { post(x, 0, y) }; break }
      for m: Float in [-1, 1] {
        let x = (ex.forearms ? rig.shoulderHalf * 1.1 : half) * m, z0: Float = ex.forearms ? 0.06 : 0; tube([V3(x, y - (ex.forearms ? 0.10 : 0), -0.32 + z0), V3(x, y - (ex.forearms ? 0.10 : 0), 0.34 + z0)], 0.0175, Stuff.steel)
        if ex.forearms { box(V3(x, y - 0.065, 0.10), V3(0.055, 0.025, 0.17), Stuff.pad, round: 0.02);  }
        tube([V3(x, y - (ex.forearms ? 0.10 : 0), -0.30), V3(x, floorY, -0.30)], 0.026, f); if !ex.forearms { tube([V3(x, y, 0.32), V3(x, floorY, 0.32)], 0.026, f) }; box(V3(x, floorY + 0.015, 0), V3(0.03, 0.015, 0.42), f)
      }
      if ex.forearms { for s in 0..<2 { let q = track { $0.at[Bone.held(s)] }[0], m: Float = s == 0 ? 1 : -1; tube([V3(q.x, y - 0.09, q.z), V3(q.x, q.y + 0.085, q.z)], 0.018, Stuff.rubber); tube([V3(q.x, y - 0.09, q.z), V3(rig.shoulderHalf * 1.1 * m, y - 0.10, q.z - 0.02)], 0.016, Stuff.steel) } }
      if ex.extras.contains(.cage) { for m: Float in [-1, 1] { post((half + 0.05) * m, -0.42, floorY + 2.35) }; tube([V3(-half - 0.35, floorY + 2.33, -0.42), V3(half + 0.35, floorY + 2.33, -0.42)], 0.0175, Stuff.steel); beam(V3(-half - 0.05, floorY + 0.03, -0.42), V3(half + 0.05, floorY + 0.03, -0.42)); for m: Float in [-1, 1] { beam(V3((half + 0.05) * m, y - 0.02, -0.42), V3(half * m, y - 0.02, -0.30), 0.02) } }
      if ex.forearms { let c = track { $0.at[Bone.chest] }[0]; box(V3(0, c.y - 0.05, c.z - 0.19), V3(0.16, 0.30, 0.04), Stuff.pad, round: 0.03); tube([V3(0, c.y - 0.05, c.z - 0.24), V3(0, floorY, c.z - 0.24)], 0.03, f) }
    case .handsFeet, .handsKnees, .sidePlank:
      let h = ex.handsHeight ?? 0, w = track { ($0.at[Bone.hand(0)] + $0.at[Bone.hand(1)]) / 2 }[0], y = floorY + h
      if ex.item == .towel, gripping {} else if gripping, ![.straps, .rings].contains(ex.item) { let g = hands0; tube([V3(-0.75, g.y, g.z), V3(0.75, g.y, g.z)], 0.0165, Stuff.steel); for x: Float in [-0.75, 0.75] { post(x, g.z, g.y) } }
      else if ex.extras.contains(.benches), ex.faceUp { for m: Float in [-1, 1] { let x = (half + 0.03) * m; cushion(V3(x, y, w.z + 0.18), 0.13, 0.42); for z: Float in [-0.12, 0.48] { beam(V3(x, y - 0.08, w.z + z), V3(x, floorY + 0.03, w.z + z), 0.026); sill(V3(x, 0, w.z + z), right, 0.12) }; beam(V3(x, y - 0.09, w.z - 0.16), V3(x, y - 0.09, w.z + 0.52), 0.022) } }
      else if ex.extras.contains(.benches) { for m: Float in [-1, 1] { benchAcross(V3(half * m + 0.12 * m, y, w.z), 0.22) } }
      else if h > 0.02, ![.straps, .rings].contains(ex.item), !ex.extras.contains(.wallFront), !ex.extras.contains(.wallSide) {
        switch ex.handsOn {
        case .ball: ball(V3(0, y - 0.312, w.z), 0.345, Stuff.ball)
        case .bigBall: ball(V3(0, y - 0.135, w.z), 0.165, Stuff.ball)
        case .halfBall: bosu(V3(0, floorY, w.z), 0.255)
        case .roller: part(rig, { (.none, V3(0, floorY + 0.085, (ex.forearms ? $0.at[Bone.forearm(0)].z * 0.55 + $0.at[Bone.hand(0)].z * 0.45 : ($0.at[Bone.hand(0)] + $0.turn[Bone.hand(0)] * V3(0, -0.075, 0)).z))) }) { m, b in m.turned([(-0.32, 0), (-0.32, 0.078), (-0.313, 0.085), (0.313, 0.085), (0.32, 0.078), (0.32, 0)], Stuff.ball, b) }
        case .bench, .seat: benchAcross(V3(0, y, w.z), 0.58)
        default: box(V3(0, floorY + h / 2, w.z), V3(0.42, h / 2, 0.2), Stuff.wood, round: 0.015)
        }
      }
      if ex.feetHeight > 0.02, ex.feetOn != .roller {
        let k = track { ($0.at[Bone.foot(0)] + $0.at[Bone.foot(1)]) / 2 }[0], t = floorY + ex.feetHeight
        switch ex.feetOn {
        case .ball: part(rig, { (.none, V3(0, floorY + 0.33, ($0.at[Bone.foot(0)].z + $0.at[Bone.foot(1)].z) / 2)) }) { m, b in m.ball(.zero, 0.33, Stuff.ball, b) }
        case .bench, .seat: benchAcross(V3(0, t, k.z), 0.50)
        default: if ex.item != .straps { box(V3(0, floorY + ex.feetHeight / 2, k.z), V3(0.35, ex.feetHeight / 2, 0.2), Stuff.wood, round: 0.015) }
        }
      }
    case .kneeling, .oneKnee: if ex.on != .floor, ex.special == nil { let h = rig.top - floorY, z: Float = -0.2; if ex.on == .bench { box(V3(0, floorY + h - 0.045, z), V3(0.17, 0.045, 0.6), Stuff.pad, round: 0.03); for q: Float in [-0.65, 0.25] { box(V3(0, (floorY + h - 0.09 + floorY) / 2, q), V3(0.03, (h - 0.09) / 2, 0.03), f); box(V3(0, floorY + 0.02, q), V3(0.26, 0.02, 0.03), f) } } else if ex.on == .halfBall { bosu(V3(0, floorY, -0.12)) } else { box(V3(0, floorY + h / 2, z), V3(0.3, h / 2, 0.45), Stuff.pad, round: 0.03) } }
    case .standing:
      if ex.on == .halfBall { bosu(V3(0, floorY, 0.02)) }
      if ex.on == .board { let y = floorY + ex.on.height; box(V3(0, y - 0.013, 0.02), V3(0.42, 0.013, 0.15), Stuff.wood, round: 0.01); let k = v.count; turned([(-0.17, 0), (-0.17, 0.060), (-0.165, 0.0645), (0.165, 0.0645), (0.17, 0.060), (0.17, 0)], Stuff.ball, Bone.world); for i in k..<v.count { let q = v[i].p, n = v[i].n; v[i].p = V3(q.z, q.y + floorY + 0.0645, q.x + 0.02); v[i].n = V3(n.z, n.y, n.x); v[i].rest = v[i].p } }
      if ex.on == .bench, !ex.extras.contains(.headBench) { let w = (0..<2).first { s in ex.positions.contains { $0.arms[s].spot == .bench } }, z = w.map { track(hand($0))[0].z + 0.02 } ?? -0.36, wide = w.map { track(hand($0))[0].x } ?? 0; benchAcross(V3(wide, Rig.benchTop, z), 0.45) }
    case .side: if let a = ex.bench {
      let m: Float = ex.rightDown ? 1 : -1, d = V3(m * cos(rad(a)), -sin(rad(a)), 0), n = V3(m * sin(rad(a)), cos(rad(a)), 0), c = track { $0.hips }[0] - d * 0.29 - n * 0.215, low = c + d * 0.26 - n * 0.06, high = c - d * 0.22 - n * 0.06, y = floorY + 0.03
      cushion(c, 0.15, 0.37, .match(up, forward, n, d))
      beam(high, V3(high.x, y, 0), 0.026); beam(low, V3(low.x, y, 0), 0.026); beam(V3(high.x, y, 0), V3(low.x, y, 0), 0.027); for x in [high.x, low.x] { sill(V3(x, y, 0), forward, 0.22) }
    } else if ex.on == .bench { benchAcross(V3(ex.rightDown ? -0.22 : 0.22, rig.top, 0.03), 0.80) }
    default: break
    }
    if ex.body == .sidePlank, ex.extras.contains(.topFoot) { let f = track { $0.at[Bone.foot(ex.rightDown ? 0 : 1)] }[0]; benchAcross(V3(f.x + (ex.rightDown ? 0.02 : -0.02), Rig.benchTop, f.z + 0.03), 0.24) }
    // Under every foot that stands higher than the floor.
    if [.standing, .oneKnee, .seated, .bridge, .lying].contains(ex.body), !(ex.item == .machine && ex.moves == .feet), ![.halfBall, .board].contains(ex.on) || ex.body != .standing {
      var seen = Set<SIMD3<Int>>()
      for (i, p) in ex.positions.enumerated() { for s in 0..<2 where p.legs[s].hips == nil {
        let h = p.legs[s].foot.y + ex.feetHeight; if h < 0.03 { continue }; rig.solve(Float(i)); let a = rig.at[Bone.foot(s)], behind = p.legs[s].foot.z < -0.25 && h > 0.25, z = a.z + (behind ? -0.02 : p.legs[s].heels != 0 ? 0.21 : 0.06), y = floorY + h
        if !seen.insert(SIMD3(Int((h * 10).rounded()), Int((z * 5).rounded()), abs(a.x) > 0.35 ? s + 1 : 0)).inserted { continue }
        let x = abs(a.x) > 0.35 ? a.x : 0
        if behind || ex.feetOn == .bench { benchAcross(V3(x, y, z), 0.42) }
        else if ex.feetOn == .weight { part(rig, { _ in (.none, V3(a.x, y - 0.08, z - 0.03)) }) { m, b in let n = m.v.count; m.dumbbell(0, 1.12); for i in n..<m.v.count { m.v[i].bone.x = b } } }
        else if ex.feetOn == .ball { if i == 0 { part(rig, { (.none, V3(0, y - 0.33, $0.at[Bone.foot(s)].z + 0.02)) }) { m, b in m.ball(.zero, 0.33, Stuff.ball, b) } } }
        else { box(V3(x, floorY + h / 2, z), V3(0.32, h / 2, p.legs[s].heels != 0 ? 0.12 : 0.19), Stuff.wood, round: 0.012) }
      } }
    }

    // ---- what the hands hold ----
    let barBone = ex.hands == .both ? Bone.bar : Bone.held(used[0])
    /// What two hands hold goes on where the forearms point, and hangs straight down once the hands are above the elbows.
    func hangs(_ r: Rig) -> V3 { let q = fores(r), bent = simd_dot((r.at[Bone.forearm(used[0])] - r.at[Bone.upperArm(used[0])]).unit, fore(r, used[0])) < 0.6; return q.y > (bent ? -0.6 : 0.15) ? -up : (q - up * 0.45).unit }
    switch ex.item {
    case .none: break
    case .dumbbells where ex.body == .handsFeet:
      // On the floor they lie flat, whatever the wrists do.
      for s in used { part(rig, { let a = $0.turn[Bone.held(s)] * right; return (.match(right, up, V3(a.x, 0, a.z).unit, up), $0.at[Bone.held(s)]) }) { m, b in let n = m.v.count; m.dumbbell(0, ex.size); for i in n..<m.v.count { m.v[i].bone.x = b } } }
    case .dumbbells: for s in used { dumbbell(s, ex.size) }
    case .dumbbell: if ex.hands != .both { dumbbell(used[0], ex.size) } else { part(rig, { let d = hangs($0); return (.match(right, up, d, abs(d.y) > 0.9 ? forward : up), hold($0) + d * (ex.extras.contains(.cupped) ? 0.075 : 0.10) + (d == -up && !ex.extras.contains(.cupped) ? ($0.turn[Bone.chest] * forward) * 0.05 : .zero)) }) { m, b in let n = m.v.count; m.dumbbell(0, ex.size * 1.1); for i in n..<m.v.count { m.v[i].bone.x = b } } }
    case .kettlebells, .kettlebell:
      let one = ex.item == .kettlebell && ex.hands == .both
      for s in one ? [0] : used {
        part(rig, { r in
          let q = fore(r, s), g = r.at[Bone.held(s)], axis = one ? (r.at[Bone.held(0)] - r.at[Bone.held(1)]).unit : r.turn[Bone.held(s)] * right, back = -(r.turn[Bone.held(s)] * up)
          let d = one ? hangs(r) : ex.bottomsUp && q.y > 0.2 ? q : q.y > 0.3 ? back * 0.8 - q * 0.6 : q.y < -0.1 ? q - up * 0.4 : q * 0.8 - up * 0.45
          return (.match(right, up, axis, -d), one ? hold(r) : g)
        }) { m, b in
          let z = ex.size; m.tube([V3(-0.062, -0.10, 0), V3(-0.058, -0.03, 0), V3(-0.035, 0, 0), V3(0.035, 0, 0), V3(0.058, -0.03, 0), V3(0.062, -0.10, 0)], 0.0155, Stuff.steel, b); m.ball(V3(0, -0.10 - 0.085 * z, 0), 0.115 * z, Stuff.bell, b)
        }
      }
    case .barbell, .smith:
      barbell(ex.size, barBone)
      if ex.item == .smith {
        // The bar runs on two rods; the frame is behind it, away from the camera.
        let z = mid(track { $0.at[Bone.bar] }).z, back: Float = abs(ex.pictures.yaw) > 90 ? 0.30 : -0.30, top = max(floorY + 2.1, track { $0.at[Bone.bar] }.map(\.y).max()! + 0.25)
        for m: Float in [-1, 1] { let x = 0.69 * m; tube([V3(x, floorY + 0.05, z), V3(x, top, z)], 0.013, Stuff.steel); beam(V3(x, floorY + 0.03, z + back), V3(x, top, z + back), 0.028); beam(V3(x, top, z + back * 1.09), V3(x, top, z - back * 0.12), 0.028); beam(V3(x, floorY + 0.03, z + back * 1.2), V3(x, floorY + 0.03, z - back * 0.9), 0.028); part(rig, { V3(x, $0.at[Bone.bar].y, $0.at[Bone.bar].z).asPlace }) { q, b in q.box(.zero, V3(0.03, 0.05, 0.034), Stuff.arm, round: 0.01, bone: b) } }
        beam(V3(-0.69, top, z + back), V3(0.69, top, z + back), 0.028)
      }
    case .ezBar:
      let w: [V3] = [V3(-0.66, 0, 0), V3(-0.30, 0, 0), V3(-0.20, 0, 0.035), V3(-0.10, 0, -0.012), V3(0.10, 0, -0.012), V3(0.20, 0, 0.035), V3(0.30, 0, 0), V3(0.66, 0, 0)]; tube(w, 0.0145, Stuff.steel, barBone)
      for m: Float in [-1, 1] { let n = v.count; disc(0.165 * ex.size, 0.045, Stuff.plate, barBone); for i in n..<v.count { v[i].p.x += 0.50 * m } }
    case .trapBar:
      part(rig, { (.none, twoHands($0)) }) { m, b in
        let y: Float = 0; m.tube([V3(0.38, y, 0), V3(0.24, y, 0.36), V3(-0.24, y, 0.36), V3(-0.38, y, 0), V3(-0.24, y, -0.36), V3(0.24, y, -0.36), V3(0.38, y, 0)], 0.0155, Stuff.steel, b)
        for q: Float in [-1, 1] { m.tube([V3(0.30 * q, y, 0.23), V3(0.30 * q, y, -0.23)], 0.0155, Stuff.steel, b); m.tube([V3(0.38 * q, y, 0), V3(0.72 * q, y, 0)], 0.024, Stuff.steel, b); let n = m.v.count; m.disc(0.25, 0.05, Stuff.plate, b); for i in n..<m.v.count { m.v[i].p.x += 0.50 * q } }
      }
    case .landmine:
      let lying = ex.body == .faceDown, bar = { (r: Rig) -> V3 in hold(r) + (ex.handle == .close ? V3(0, 0.115, 0) : ex.handle == .lat ? lying ? V3(0, -0.24, 0) : V3(0, 0.034, 0) : .zero) }
      // One end stays on the floor, 2 m away.
      let back = ex.from == .behind, long: Float = back ? 1.75 : 2.25, z = hands0.z + (back ? -1 : 1) * sqrt(max(0.4, long * long - pow(hands0.y - floorY, 2))), p = V3(0, floorY + 0.05, z)
      part(rig, { let d = bar($0) - p, r = Rot.match(right, up, d, abs(d.unit.y) > 0.95 ? forward : up); return (Rot(r[0] * (simd_length(d) / long), r[1], r[2]), p) }) { m, b in
        m.tube([V3(0, 0, 0), V3(1.92, 0, 0)], 0.0165, Stuff.steel, b); m.tube([V3(1.90, 0, 0), V3(2.30, 0, 0)], 0.027, Stuff.steel, b); let n = m.v.count; m.disc(0.20 * ex.size, 0.05, Stuff.plate, b); for i in n..<m.v.count { m.v[i].p.x += back ? 2.0 : 1.95 }
      }
      box(V3(0, floorY + 0.02, z), V3(0.14, 0.02, 0.14), f)
      if ex.handle == .close { for s in used { part(rig, { ($0.turn[Bone.held(s)], $0.at[Bone.held(s)]) }) { m, b in m.tube([V3(-0.075, 0, 0), V3(0.075, 0, 0)], 0.0175, Stuff.rubber, b) }; for x: Float in [-0.075, 0.075] { link(rig, 0.011, Stuff.arm, bar) { $0.at[Bone.held(s)] + $0.turn[Bone.held(s)] * V3(x, 0, 0) } } } }
      if ex.handle == .lat { let w = half + 0.10
        if lying { part(rig, { (.none, hold($0)) }) { m, b in for q: Float in [-1, 1] { m.tube([V3((half - 0.09) * q, 0, 0), V3((half + 0.08) * q, 0, 0)], 0.018, Stuff.rubber, b); m.tube([V3((half + 0.08) * q, 0, 0), V3((half + 0.08) * q, -0.24, 0)], 0.016, Stuff.arm, b) }; m.tube([V3(-half - 0.08, -0.24, 0), V3(half + 0.08, -0.24, 0)], 0.018, Stuff.arm, b) } }
        else { part(rig, { (.none, hold($0)) }) { m, b in m.tube([V3(-w, 0, 0), V3(w, 0, 0)], 0.0165, Stuff.arm, b); for q: Float in [-1, 1] { m.tube([V3((half - 0.075) * q, 0, 0), V3(w * q, 0, 0)], 0.019, Stuff.rubber, b) } } } }
    case .plate:
      part(rig, { r in let c = hold(r), n = ex.hands == .both ? simd_cross(r.at[Bone.held(0)] - r.at[Bone.held(1)], fores(r)) : r.turn[Bone.held(used[0])] * up; return (.match(right, up, n, up), ex.hands == .both ? c : c + fores(r) * (ex.at(r.now).arms[used[0]].open ? 0.165 : 0.12)) }) { m, b in m.disc(0.20 * ex.size, 0.042, Stuff.plate, b) }
    case .plates: for s in used { part(rig, { (.match(right, up, $0.turn[Bone.held(s)] * up, fore($0, s)), $0.at[Bone.held(s)] + (fore($0, s) - up * 0.3).unit * 0.14) }) { m, b in m.disc(0.16 * ex.size, 0.035, Stuff.plate, b) } }
    case .medicineBall: part(rig, { r in let p = ex.at(r.now); if let z = p.ballOnFloor { return (.none, V3(0, floorY + 0.145 * ex.size, z)) }; return (.none, (ex.hands == .both ? hold(r) + fores(r) * 0.03 : hold(r) + r.turn[Bone.held(used[0])] * up * 0.13) + p.thrown) }) { m, b in m.ball(.zero, 0.145 * ex.size, Stuff.ball, b) }
    case .wheel: part(rig, { (.none, twoHands($0)) }) { m, b in m.tube([V3(-0.17, 0, 0), V3(0.17, 0, 0)], 0.016, Stuff.steel, b); m.disc(0.10, 0.05, Stuff.plate, b) }
    case .stick: turned([(-0.75, 0), (-0.75, 0.014), (0.75, 0.014), (0.75, 0)], Stuff.wood, barBone)
    case .towel:
      if gripping {
        // Round a post in front of the hands.
        let z = track { $0.at[Bone.foot(0)] }.map(\.z).max()! + 0.32, y = hands0.y, top = floorY + 1.95; tube([V3(hands0.x, floorY + 0.03, z), V3(hands0.x, top, z)], 0.032, f); sill(V3(hands0.x, 0, z), right, 0.24); sill(V3(hands0.x, 0, z), forward, 0.20)
        for s in used { for q: Float in [-0.035, 0.035] { link(rig, 0.017, Stuff.band, { $0.at[Bone.held(s)] }, { _ in V3(hands0.x + q, y + 0.01, z) }) }; part(rig, { ($0.turn[Bone.held(s)], $0.at[Bone.held(s)]) }) { m, b in m.tube([V3(-0.13, 0, 0), V3(0.08, 0, 0)], 0.019, Stuff.band, b) } }
        let n = v.count; disc(0.045, 0.07, Stuff.band, Bone.world, hole: 0); for i in n..<v.count { let q = v[i].p, k = v[i].n; v[i].p = V3(q.y + hands0.x, q.x + y + 0.01, q.z + z); v[i].n = V3(k.y, k.x, k.z) }
      } else if ex.hands == .both { link(rig, 0.02, Stuff.band, hand(0), hand(1)) } else { let y = floorY + 2.4; link(rig, 0.02, Stuff.band, hand(used[0]), { V3($0.at[Bone.held(used[0])].x, y, 0) }) }
    case .ropes:
      // Heavy ropes on the floor, with a wave running along each: the hand that is up sends a crest, the other a dip.
      let n = 22, long: Float = 2.3, far = hands0.z + long, mean = mid(track(hold)).y
      for s in used { let m: Float = s == 0 ? 1 : -1; func at(_ i: Int) -> (Rig) -> V3 { { r in let h = r.at[Bone.held(s)], u = Float(i) / Float(n), q: Float = h.y > mean ? 1 : -1, w = sin(u * .pi * 5) * q * 0.17 * sin(u * .pi) * (1 - 0.35 * u); return V3(mix(h.x, 0.07 * m, u), max(floorY + 0.026, mix(h.y, floorY + 0.03, 1 - pow(1 - u, 1.7)) + w), mix(h.z, far, u)) } }
        for i in 0..<n { link(rig, 0.024, Stuff.rubber, at(i), at(i + 1)); part(rig, { at(i)($0).asPlace }) { k, b in k.ball(.zero, 0.024, Stuff.rubber, b) } } }
      beam(V3(0, floorY + 0.03, far + 0.05), V3(0, floorY + 0.30, far + 0.05), 0.03); sill(V3(0, 0, far + 0.05), right, 0.22)
    case .hammer: part(rig, { let q = fores($0); return (.match(right, up, q, abs(q.y) > 0.9 ? forward : up), hold($0)) }) { m, b in m.tube([V3(-0.15, 0, 0), V3(0.62, 0, 0)], 0.016, Stuff.wood, b); m.box(V3(0.62, 0, 0), V3(0.045, 0.10, 0.045), Stuff.bell, round: 0.01, bone: b) }
    case .tire: part(rig, { let h = hold($0), y = min(1.0, h.y - floorY - 0.09), d = h - V3(0, floorY + 0.09, h.z + sqrt(max(0.0004, 1.02 * 1.02 - y * y))); return (.match(up, right, d.off(right), right), V3(0, h.y, h.z)) }) { m, b in let n = m.v.count; m.turned([(-0.13, 0.26), (-0.14, 0.42), (-0.10, 0.52), (0.10, 0.52), (0.14, 0.42), (0.13, 0.26), (-0.13, 0.26)], Stuff.plate, b, sides: 72); for i in n..<m.v.count { let q = m.v[i].p, k = m.v[i].n; m.v[i].p = V3(q.y, q.z - 0.50, q.x) ; m.v[i].n = V3(k.y, k.z, k.x) } }
    case .straps, .rings:
      let y = floorY + 2.6, feet = ex.handle == .ankle
      for s in 0..<2 {
        let e: (Rig) -> V3 = feet ? { $0.at[Bone.foot(s)] + V3(0, 0.03, 0) } : hand(s), z = track(e)[0]
        link(rig, 0.009, Stuff.band, e, { _ in V3(z.x * 0.7, max(y, rig.barY + 0.5), z.z + (ex.body == .standing ? 0.7 : 0)) })
        if !feet { if ex.item == .rings { part(rig, { ($0.turn[Bone.held(s)], $0.at[Bone.held(s)]) }) { m, b in let n = 20; m.tube((0...n).map { let a = 2 * Float.pi * Float($0) / Float(n); return V3(sin(a) * 0.11, 0, cos(a) * 0.11) }, 0.014, Stuff.wood, b) } } else { part(rig, { ($0.turn[Bone.held(s)], $0.at[Bone.held(s)]) }) { m, b in m.tube([V3(-0.075, 0, 0), V3(0.075, 0, 0)], 0.017, Stuff.bell, b) } } }
      }
    case .tricepsBar:
      part(rig, { (.match(right, up, $0.turn[Bone.bar] * right, $0.turn[Bone.held(0)] * right), $0.at[Bone.bar]) }) { m, b in
        for y: Float in [-0.085, 0.085] { m.tube([V3(-0.30, 0, 0), V3(-0.25, y, 0), V3(0.25, y, 0), V3(0.30, 0, 0)], 0.0145, Stuff.steel, b) }
        for q: Float in [-1, 1] { m.tube([V3(half * q, -0.085, 0), V3(half * q, 0.085, 0)], 0.016, Stuff.steel, b); m.tube([V3(0.30 * q, 0, 0), V3(0.55 * q, 0, 0)], 0.022, Stuff.steel, b); let n = m.v.count; m.disc(0.165 * ex.size, 0.05, Stuff.plate, b); for i in n..<m.v.count { m.v[i].p.x += 0.40 * q } }
      }
    case .barbells:
      for s in used { let push = ex.body == .handsFeet, long: Float = push ? 0.52 : 0.43, off = long - 0.12; part(rig, { (push ? Rot.about(up, 90) : $0.turn[Bone.held(s)], $0.at[Bone.held(s)]) }) { m, b in
        m.tube([V3(-long, 0, 0), V3(long, 0, 0)], 0.016, Stuff.steel, b); for q: Float in [-1, 1] { let n = m.v.count; m.disc(push ? 0.2 : 0.15, 0.05, Stuff.plate, b); for i in n..<m.v.count { m.v[i].p.x += off * q } } } }
    case .wristRoller:
      turned([(-0.32, 0), (-0.32, 0.019), (0.32, 0.019), (0.32, 0)], Stuff.wood, barBone)
      // The rope gets shorter with every turn of the stick.
      let drop: (Rig) -> V3 = { $0.at[Bone.bar] - up * mix(1.0, 0.36, $0.now / $0.ex.last) }
      link(rig, 0.008, Stuff.rubber, { $0.at[Bone.bar] }, { drop($0) + up * 0.14 }); part(rig, { (.match(right, up, abs(ex.pictures.yaw) > 60 && abs(ex.pictures.yaw) < 120 ? right : forward, up), drop($0)) }) { m, b in m.disc(0.15 * ex.size, 0.042, Stuff.plate, b) }
      part(rig, { (.none, $0.at[Bone.bar]) }) { m, b in let n = m.v.count; m.disc(0.032, 0.09, Stuff.rubber, b, hole: 0); _ = n }
    case .cambered:
      // The bend in the middle makes room for the bench.
      part(rig, { (.none, $0.at[Bone.bar]) }) { m, b in m.tube([V3(-1.0, 0, 0), V3(-0.27, 0, 0), V3(-0.22, -0.20, 0), V3(0.22, -0.20, 0), V3(0.27, 0, 0), V3(1.0, 0, 0)], 0.0165, Stuff.steel, b); for q: Float in [-1, 1] { let n = m.v.count; m.disc(0.19 * ex.size, 0.05, Stuff.plate, b); for i in n..<m.v.count { m.v[i].p.x += 0.80 * q } } }
    case .bigBall: part(rig, { let h = hold($0); return (.none, V3(h.x, max(floorY + 0.33, h.y), h.z)) }) { m, b in m.ball(.zero, 0.33, Stuff.ball, b) }
    case .rope where ex.body == .standing:
      // It hangs from above and goes through both hands.
      let feet = track { ($0.at[Bone.foot(0)] + $0.at[Bone.foot(1)]) / 2 }[0], step = ex.positions[0].moved.y; if step > 0.03 { box(V3(0, floorY + step / 2, feet.z + 0.05), V3(0.35, step / 2, 0.2), Stuff.wood, round: 0.015) }
      let top = V3(0, floorY + 3.1, track { $0.at[Bone.held(0)].y > $0.at[Bone.held(1)].y ? $0.at[Bone.held(0)] : $0.at[Bone.held(1)] }[0].z + 0.06), high: (Rig) -> V3 = { $0.at[Bone.held(0)].y > $0.at[Bone.held(1)].y ? $0.at[Bone.held(0)] : $0.at[Bone.held(1)] }, low: (Rig) -> V3 = { $0.at[Bone.held(0)].y > $0.at[Bone.held(1)].y ? $0.at[Bone.held(1)] : $0.at[Bone.held(0)] }
      link(rig, 0.021, Stuff.wood, { _ in top }, high); link(rig, 0.021, Stuff.wood, high, low); link(rig, 0.021, Stuff.wood, low) { let l = low($0); return V3(l.x * 0.5, min(l.y - 0.02, max(floorY + 0.03, l.y - 0.75)), l.z + 0.04) }
    case .rope: tube([V3(0, max(rig.barY + 0.9, floorY + 2.9), 0), V3(0, floorY + 0.10, 0)], 0.021, Stuff.wood)
    case .pole: tube([V3(0, floorY + 0.03, 0), V3(0, max(floorY + 2.25, (0..<2).flatMap { s in track(hand(s)).map(\.y) }.max()! + 0.06), 0)], 0.024, Stuff.steel); let n = v.count; disc(0.30, 0.05, Stuff.plate, Bone.world, hole: 0); for i in n..<v.count { let q = v[i].p, k = v[i].n; v[i].p = V3(q.y, q.x + floorY + 0.025, q.z); v[i].n = V3(k.y, k.x, k.z) }
    case .cable, .band: pull(rig, start, hands0)
    case .machine: if let s = ex.special { special(rig, s, start, column) } else { machine(rig, start, column) }
    }

    // ---- the rest of the room ----
    let low = track { $0.hips }.map { $0.z }.min()!
    extras(rig, used); more(rig, used)
    if ex.extras.contains(.wallBehind) {
      // Right behind the back, or behind the ball that is between them.
      let back = ex.body == .standing ? least(rig, [Bone.pelvis, Bone.spine, Bone.chest]) { $0.z } ?? low - 0.135 : low - 0.135, z = ex.extras.contains(.ballBehind) ? back - 0.62 : back
      if ex.extras.contains(.ballBehind) { let y0 = track { $0.hips }[0].y; part(rig, { (.none, V3(0, $0.hips.y * 0.5 + y0 * 0.5 + 0.26, back - 0.30)) }) { m, b in m.ball(.zero, 0.32, Stuff.ball, b) } }
      box(V3(0, floorY + 1.15, z - 0.022), V3(0.6, 1.15, 0.02), Stuff.wall)
    }
    if ex.extras.contains(.wallFront), ex.handsStay { let z = track { ($0.at[Bone.hand(0)] + $0.at[Bone.hand(1)]) / 2 }[0].z; box(V3(0, floorY + 1.15, z + 0.040), V3(0.6, 1.15, 0.02), Stuff.wall) }
    else if ex.extras.contains(.wallFront) { let z = track { ($0.at[Bone.hand(0)] + $0.at[Bone.hand(1)]) / 2 }.map { $0.z }.max()!; box(V3(0, floorY + 1.15, z + 0.06), V3(0.6, 1.15, 0.02), Stuff.wall) }
    if ex.extras.contains(.preacher) {
      rig.solve(0); let s = used[0], a = rig.at[Bone.upperArm(s)], b = rig.at[Bone.forearm(s)], d = (b - a).unit, n = V3(0, d.z, -d.y).unit * (d.z >= 0 ? 1 : -1), c = a + d * 0.24 - n * 0.095
let m = Rot.match(up, forward, V3(0, n.y, n.z), V3(0, -d.y, -d.z)); cushion(V3(0, c.y + n.y * 0.04, c.z + n.z * 0.04), 0.26, 0.21, m); let k = V3(0, c.y - n.y * 0.05, c.z - n.z * 0.05), foot = V3(0, floorY + 0.03, max(c.z + 0.02, start.z + 0.42)); beam(k, foot, 0.028); sill(foot); beam(V3(0, floorY + 0.03, start.z), foot, 0.027)
    }
    if ex.extras.contains(.chestPad), !(ex.moves == .shoulders && ex.body == .standing) { let c = chestPad(rig); rig.solve(0); let r = rig.turn[Bone.chest]; cushion(c, 0.15, 0.17, r * .lean(-90)); let k = c + r * V3(0, 0, 0.09), z = k.z + 0.03; beam(k, V3(0, k.y, z), 0.024); beam(V3(0, k.y + 0.03, z), V3(0, floorY + 0.03, z), 0.027); beam(V3(0, floorY + 0.03, start.z), V3(0, floorY + 0.03, z), 0.027) }
    if ex.extras.contains(.ankles) { let k = track { ($0.at[Bone.foot(0)] + $0.at[Bone.foot(1)]) / 2 }[0], d: Float = [.kneeling, .faceDown].contains(ex.body) ? 0 : 1; roller(k + (d == 0 ? V3(0, 0.10, 0.03) : V3(0, 0.05, 0.11)), 0.27); tube([V3(0.27, k.y + 0.08, k.z + 0.05), V3(0.27, floorY, k.z + 0.05)], 0.02, f) }
    if ex.extras.contains(.rail), ex.body != .dips { let h = track(hand(ex.hands == .right ? 0 : 1))[0]; tube([V3(h.x - 0.25, h.y, h.z), V3(h.x + 0.25, h.y, h.z)], 0.018, Stuff.steel); post(h.x, h.z, h.y, 0.022) }
    if ex.extras.contains(.treadmill) { box(V3(0, floorY - 0.05, 0.05), V3(0.36, 0.05, 0.95), Stuff.plate, round: 0.02); for x: Float in [-0.38, 0.38] { tube([V3(x, floorY, 0.85), V3(x, floorY + 1.15, 1.0)], 0.028, f); tube([V3(x, floorY + 0.95, 0.97), V3(x, floorY + 0.95, 0.5)], 0.02, f) }; box(V3(0, floorY + 1.17, 0.98), V3(0.4, 0.09, 0.03), Stuff.plate, turn: .lean(-25)) }
    if ex.extras.contains(.elliptical) { for s in 0..<2 { let m: Float = s == 0 ? 1 : -1; link(rig, 0.022, f, { $0.at[Bone.foot(s)] + V3(0, -0.10, -0.1) }, { _ in V3(0.12 * m, floorY + 0.25, 0.9) }); link(rig, 0.018, f, hand(s), { _ in V3(0.2 * m, floorY + 0.25, 0.85) }) }; let k = v.count; disc(0.27, 0.12, Stuff.plate, Bone.world); for i in k..<v.count { v[i].p += V3(0, floorY + 0.28, 0.98) }; box(V3(0, floorY + 0.015, 0.2), V3(0.3, 0.015, 0.95), f) }
    if ex.extras.contains(.stairs) { for i in 0..<5 { let h = 0.2 * Float(i + 1); box(V3(0, floorY + h / 2, 0.30 + 0.28 * Float(i)), V3(0.4, h / 2, 0.14), Stuff.wood) } }
  }

  /// Weights on a belt, on the lap or on the back, and other small things the body carries.
  mutating func extras(_ rig: Rig, _ used: [Int]) {
    let ex = rig.ex, e = ex.extras, across = abs(ex.pictures.yaw) > 60 && abs(ex.pictures.yaw) < 120
    func feet(_ r: Rig) -> V3 { (r.at[Bone.foot(0)] + r.at[Bone.foot(1)]) / 2 }
    if e.contains(.belt) {
      let zero = (rig.rest[Bone.thigh(0)] + rig.rest[Bone.thigh(1)]) / 2, waist = v.filter { $0.tag < 22 && [Bone.pelvis, Bone.spine].contains($0.bone.x) && abs($0.p.y - zero.y - 0.10) < 0.02 }.map { $0.p - zero }
      let front = waist.map(\.z).max()!, back = waist.map(\.z).min()!, wide = waist.map(\.x).max()!
      let top: (Rig) -> V3 = { $0.hips + $0.turn[Bone.pelvis] * V3(0, 0.06, 0.155) }, low: (Rig) -> V3 = { top($0) + V3(0, -0.46, 0.04) }
      for s in 0..<2 { link(rig, 0.007, Stuff.steel, { top($0) + $0.turn[Bone.pelvis] * V3(s == 0 ? 0.12 : -0.12, 0.03, -0.03) }, { low($0) + V3(0, 0.05, 0) }) }
      part(rig, { (.match(right, up, across ? right : forward, up), low($0)) }) { m, b in m.disc(0.17, 0.045, Stuff.plate, b) }
      part(rig, { ($0.turn[Bone.pelvis], $0.hips) }) { m, b in m.tube((0...24).map { let a = 2 * Float.pi * Float($0) / 24; return V3(sin(a) * wide, 0.10, cos(a) * (front - back) / 2 + (front + back) / 2) }, 0.017, Stuff.rubber, b) }
    }
    if e.contains(.lap) { part(rig, { r in let d = (r.at[Bone.shin(0)] - r.at[Bone.thigh(0)]).unit, n = (r.turn[Bone.thigh(0)] * forward).off(d).unit; return (.match(right, up, n, d), (r.at[Bone.thigh(0)] + r.at[Bone.thigh(1)]) / 2 + d * 0.24 + n * 0.128) }) { m, b in m.disc(0.19, 0.055, Stuff.plate, b) } }
    for (x, b0, y) in [(Extra.onBack, Bone.chest, Float(0.02)), (.onHips, Bone.spine, 0.06)] where e.contains(x) {
      let rest = rig.rest, bones: Set<Int> = [Bone.pelvis, Bone.spine, Bone.chest]
      let deep = -v.filter { $0.tag < 22 && bones.contains($0.bone.x) && abs($0.p.y - rest[b0].y - y) < 0.10 && abs($0.p.x) < 0.14 }.map(\.p.z).min()!
      part(rig, { r in (.match(right, up, r.turn[b0] * forward, r.turn[b0] * up), r.at[b0] + r.turn[b0] * V3(0, y, -deep - 0.018 - rest[b0].z)) }) { m, b in m.disc(0.19, 0.045, Stuff.plate, b) }
    }
    if e.contains(.onChest) {
      let y: Float = 0.20, rest = rig.rest[Bone.chest], deep = v.filter { $0.tag < 22 && $0.bone.x == Bone.chest && abs($0.p.y - rest.y - y) < 0.05 && abs($0.p.x) < 0.12 }.map(\.p.z).max() ?? 0.15
      part(rig, { r in (.match(right, up, r.turn[Bone.chest] * V3(0, 0.12, 1), r.turn[Bone.chest] * up), r.at[Bone.chest] + r.turn[Bone.chest] * V3(0, y - 0.02, deep - rest.z + 0.024)) }) { m, b in m.disc(0.155, 0.042, Stuff.plate, b) }
    }
    if e.contains(.calfStrap) { let r = rig; r.solve(0); let k = mix((r.at[Bone.shin(0)] + r.at[Bone.shin(1)]) / 2, feet(r), 0.62), n = (r.turn[Bone.shin(0)] * V3(0, 0, -1)); let c = k + n * 0.115; roller(c, 0.27); for x: Float in [-0.27, 0.27] { beam(V3(x, c.y, c.z), V3(x, floorY + 0.03, c.z), 0.02); beam(V3(x, floorY + 0.03, c.z - 0.12), V3(x, floorY + 0.03, c.z + 0.40), 0.024) }; beam(V3(-0.27, floorY + 0.03, c.z + 0.40), V3(0.27, floorY + 0.03, c.z + 0.40), 0.024) }
    if e.contains(.thighPad) {
      rig.solve(0); let k = (rig.at[Bone.shin(0)] + rig.at[Bone.shin(1)]) / 2, h = rig.hips, at = mix(h, k, 0.74), low = v.filter { $0.tag < 22 && [Bone.thigh(0), Bone.thigh(1)].contains($0.bone.x) }.map { rig.skin($0.bone.x, $0.p) }.filter { abs($0.z - at.z) < 0.05 }.map(\.y).max() ?? at.y + 0.09
      roller(V3(0, low + 0.050, at.z), 0.25); beam(V3(0, low + 0.02, at.z), V3(0, floorY + 0.03, at.z), 0.022); beam(V3(0, floorY + 0.03, h.z), V3(0, floorY + 0.03, at.z), 0.029)
    }
    if e.contains(.staircase) { let f = { rig.solve(0); return feet(rig) }(), h = ex.feetHeight; for i in 1..<4 { let y = h * Float(i + 1); box(V3(0, floorY + y / 2, f.z + 0.20 + 0.27 * Float(i)), V3(0.42, y / 2, 0.135), Stuff.wood, round: 0.008) }
      let x: Float = -0.40, a = V3(x, floorY + h + 0.95, f.z + 0.12), b = a + V3(0, h * 3, 0.81); tube([a, b], 0.020, Stuff.steel); tube([a, V3(x, floorY, a.z)], 0.016, Stuff.steel); tube([b, V3(x, floorY + h * 4, b.z)], 0.016, Stuff.steel) }
    if e.contains(.betweenFeet) { part(rig, { r in let d = (r.at[Bone.foot(0)] - r.at[Bone.shin(0)]).unit; return (.match(right, up, d, r.turn[Bone.foot(0)] * forward), feet(r) + d * 0.055 + (r.turn[Bone.foot(0)] * forward) * 0.03) }) { m, b in let n = m.v.count; m.dumbbell(0, ex.size); for i in n..<m.v.count { m.v[i].bone.x = b } } }
    if e.contains(.blaster) {
      // A bent plate on a strap round the neck; its ends hold the elbows.
      func at(_ x: Float, _ y: Float) -> V3 { V3(x, y, 0.158 - 1.3 * x * x) }
      let xs = (0...14).map { -0.245 + 0.035 * Float($0) }
      for i in 0..<14 { let a = at(xs[i], 0.29), b = at(xs[i + 1], 0.29); box((a + b) / 2, V3(simd_distance(a, b) / 2 + 0.004, 0.052, 0.009), Stuff.stack, round: 0.004, turn: .match(right, up, b - a, up), bone: Bone.chest) }
      for m: Float in [-1, 1] { tube([at(0.10 * m, 0.34), V3(0.105 * m, 0.46, 0.150), V3(0.095 * m, 0.60, 0.085), V3(0.075 * m, 0.655, -0.02)], 0.011, Stuff.rubber, Bone.chest) }
    }
    if e.contains(.kneeBall) { part(rig, { (.none, ($0.at[Bone.shin(0)] + $0.at[Bone.shin(1)]) / 2 + V3(0, 0.02, 0.02)) }) { m, b in m.ball(.zero, 0.05, Stuff.band, b) } }
    if e.contains(.ankleBall) { part(rig, { (.none, feet($0) + V3(0, 0.03, -0.01)) }) { m, b in m.ball(.zero, 0.05, Stuff.band, b) } }
    for (x, k) in [(Extra.rollerThighs, Float(0.62)), (.rollerCalves, 1.45), (.rollerAnkles, 1.82)] where e.contains(x) {
      // It rolls on the floor under the leg that lies on it.
      let s = (0..<2).min { ex.positions[0].legs[$0].knees < ex.positions[0].legs[$1].knees }!
      part(rig, { r in let a = r.at[Bone.thigh(s)], b = r.at[Bone.shin(s)], c = r.at[Bone.foot(s)]; return (.none, V3(0, floorY + 0.085, k < 1 ? mix(a, b, k).z : mix(b, c, k - 1).z)) }) { m, b in m.turned([(-0.30, 0), (-0.30, 0.078), (-0.293, 0.085), (0.293, 0.085), (0.30, 0.078), (0.30, 0)], Stuff.ball, b) }
    }
    if e.contains(.bandBack) { for s in 0..<2 { let m: Float = s == 0 ? 1 : -1; link(rig, 0.0125, Stuff.band, { $0.at[Bone.held(s)] + V3(0.05 * m, 0, 0) }, { $0.at[Bone.shin(s)] + V3(0, -0.055, 0.03) }) } }
  }

  /// A round pad across, as leg machines have.
  mutating func roller(_ c: V3, _ half: Float, _ bone: Int = Bone.world) {
    let n = v.count; turned([(-half, 0), (-half, 0.045), (-half + 0.01, 0.055), (half - 0.01, 0.055), (half, 0.045), (half, 0)], Stuff.pad, bone); for i in n..<v.count { v[i].p += c }
  }
}
