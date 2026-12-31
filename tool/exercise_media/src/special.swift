import Foundation
import simd

/// Machines and other things that are drawn as what they are: every one has its own few lines here.
extension Mesh {
  // ---- pieces ----
  /// A flat strap between two points; `wide` is the direction of its width.
  mutating func strap(_ rig: Rig, _ w: Float, _ thick: Float, _ tag: Int, _ a: @escaping (Rig) -> V3, _ b: @escaping (Rig) -> V3, _ wide: @escaping (Rig) -> V3) {
    part(rig, { let p = a($0), d = b($0) - p, l = max(0.001, simd_length(d)), m = Rot.match(right, up, d, wide($0)); return (Rot(m[0] * l, m[1], m[2]), p) }) { m, k in m.box(V3(0.5, 0, 0), V3(0.5, w, thick), tag, round: 0.002, bone: k) }
  }
  /// An arc of flat pieces round the local up axis, from angle to angle; 0 is to the right, 90 to the front.
  mutating func arc(_ rx: Float, _ rz: Float, _ from: Float, _ to: Float, _ w: Float, _ thick: Float, _ tag: Int, _ bone: Int, mid: V3 = .zero, n: Int = 14) {
    func p(_ i: Int) -> V3 { let a = rad(from + (to - from) * Float(i) / Float(n)); return mid + V3(cos(a) * rx, 0, sin(a) * rz) }
    for i in 0..<n { let a = p(i), b = p(i + 1); box((a + b) / 2, V3(simd_distance(a, b) / 2 + thick * 0.6, w, thick), tag, round: 0.002, turn: .match(right, up, b - a, up), bone: bone) }
  }
  /// How thick a leg is at `k` of the way along a bone.
  func girth(_ rig: Rig, _ a: Int, _ b: Int, _ k: Float) -> Float {
    let p = rig.rest[a], q = rig.rest[b], d = (q - p).unit, c = mix(p, q, k)
    return v.filter { $0.tag < 22 && $0.bone.x == a && abs(simd_dot($0.p - c, d)) < 0.025 }.map { simd_length(($0.p - c).off(d)) }.max() ?? 0.07
  }
  /// A loop band round both legs: round the outside of each, and straight across in front and behind.
  mutating func loopBand(_ rig: Rig, _ thighs: Bool) {
    let k: Float = thighs ? 0.80 : 0.80, w: Float = 0.026
    func a(_ s: Int) -> Int { thighs ? Bone.thigh(s) : Bone.shin(s) }; func b(_ s: Int) -> Int { thighs ? Bone.shin(s) : Bone.foot(s) }
    let r = girth(rig, a(0), b(0), k) + 0.004
    func ring(_ g: Rig, _ s: Int) -> (c: V3, d: V3, out: V3, n: V3) {
      let c = mix(g.at[a(s)], g.at[b(s)], k), o = mix(g.at[a(1 - s)], g.at[b(1 - s)], k), d = (g.at[b(s)] - g.at[a(s)]).unit
      var out = (c - o).off(d); if simd_length(out) < 0.02 { out = (g.turn[a(s)] * right * (s == 0 ? 1 : -1)).off(d) }; out = out.unit
      return (c, d, out, simd_cross(d, out) * (s == 0 ? 1 : -1))
    }
    for s in 0..<2 { part(rig, { let q = ring($0, s); return (Rot(q.out, -q.d, simd_cross(q.out, -q.d)), q.c) }) { m, i in m.arc(r, r, -90, 90, w, 0.005, Stuff.band, i) } }
    for m: Float in [-1, 1] { strap(rig, w, 0.005, Stuff.band, { let q = ring($0, 0); return q.c + q.n * (r * m) }, { let q = ring($0, 1); return q.c + q.n * (r * m) }, { -(ring($0, 0).d + ring($0, 1).d) }) }
  }
  /// The size of the body at a height above the hips: how far forward, back and to the side.
  func girdle(_ rig: Rig, _ y: Float) -> (front: Float, back: Float, wide: Float) {
    let zero = (rig.rest[Bone.thigh(0)] + rig.rest[Bone.thigh(1)]) / 2, l = v.filter { $0.tag < 22 && [Bone.pelvis, Bone.spine].contains($0.bone.x) && abs($0.p.y - zero.y - y) < 0.02 }.map { $0.p - zero }
    return (l.map(\.z).max() ?? 0.13, l.map(\.z).min() ?? -0.13, l.map(\.x).max() ?? 0.18)
  }
  /// A band from a point, both ends round the hips.
  mutating func hipBand(_ rig: Rig, _ p: V3, behind: Bool) {
    let y: Float = 0.06, g = girdle(rig, y), rz = (g.front - g.back) / 2 + 0.005, rx = g.wide + 0.005, mid = V3(0, y, (g.front + g.back) / 2)
    part(rig, { ($0.turn[Bone.pelvis], $0.hips) }) { m, b in m.arc(rx, rz, behind ? 0 : 180, behind ? 180 : 360, 0.022, 0.006, Stuff.band, b, mid: mid, n: 20) }
    for m: Float in [-1, 1] { strap(rig, 0.020, 0.006, Stuff.band, { _ in p + V3(0.02 * m, 0, 0) }, { $0.hips + $0.turn[Bone.pelvis] * (mid + V3(rx * m, 0, 0)) }, { $0.turn[Bone.pelvis] * up }) }
  }
  /// The half ball: a dome on its flat board.
  mutating func bosu(_ at: V3, _ high: Float = 0.215, _ r: Float = 0.34) {
    let n = 28, from = v.count; turned((0...n).map { let k = Float($0) / Float(n), x = sin(k * .pi / 2); return (high * pow(max(0, 1 - pow(1 - x, 3)), 0.5), r * (1 - x)) }.map { ($0.0 - 0, $0.1) }, Stuff.ball, Bone.world, sides: 72)
    turned([(-0.045, 0), (-0.045, r + 0.01), (-0.035, r + 0.022), (-0.012, r + 0.022), (0, r + 0.01), (0, 0)], Stuff.stack, Bone.world, sides: 72)
    for i in from..<v.count { let q = v[i].p, k = v[i].n; v[i].p = at + V3(q.y, q.x + 0.045, q.z); v[i].n = V3(k.y, k.x, k.z); v[i].rest = v[i].p }
  }
  /// A short bar to hold, along the hand.
  mutating func grips(_ rig: Rig, _ used: [Int]) { for s in used { part(rig, { ($0.turn[Bone.held(s)], $0.at[Bone.held(s)]) }) { m, b in m.tube([V3(-0.085, 0, 0), V3(0.078, 0, 0)], 0.018, Stuff.rubber, b) } } }
  /// A plate on a lever, seen from the side.
  mutating func loaded(_ rig: Rig, _ r: Float, _ at: @escaping (Rig) -> V3) { part(rig, { (.none, at($0)) }) { m, b in m.disc(r, 0.05, Stuff.plate, b, hole: 0); m.turned([(-0.05, 0), (-0.05, 0.022), (0.05, 0.022), (0.05, 0)], Stuff.steel, b) } }
  /// An incline bench whose back rest comes up to `top` and goes down away from the lifter.
  mutating func inclineAhead(_ top: V3, _ d: V3) {
    let n = V3(0, d.z, -d.y).unit, long: Float = 0.36, c = top + d * long, m = Rot.match(up, forward, n, d), end = top + d * long * 2, seatY = max(floorY + 0.36, end.y - 0.02)
    cushion(c, 0.15, long, m); cushion(V3(top.x, seatY, end.z + 0.17), 0.16, 0.17)
    let under = c - n * 0.09, base = V3(top.x, floorY + 0.03, 0), rear = V3(top.x, base.y, max(top.z + 0.10, c.z - 0.22)), front = V3(top.x, base.y, end.z + 0.24)
    beam(under - d * 0.2, rear, 0.024); beam(under + d * long * 0.9, V3(top.x, seatY - 0.09, end.z + 0.06), 0.024); beam(V3(top.x, seatY - 0.09, end.z), V3(top.x, seatY - 0.09, end.z + 0.30), 0.024)
    beam(V3(top.x, seatY - 0.09, end.z + 0.16), front, 0.026); beam(rear, front, 0.027); sill(rear, right, 0.22); sill(front, right, 0.22)
  }

  // ---- things round the room that only a few exercises need ----
  mutating func more(_ rig: Rig, _ used: [Int]) {
    let ex = rig.ex, e = ex.extras; func track(_ q: (Rig) -> V3) -> [V3] { ex.moments.map { rig.solve($0); return q(rig) } }
    if e.contains(.footPlates) {
      for s in 0..<2 { let f = track { $0.at[Bone.foot(s)] }[0]; box(V3(f.x, floorY - 0.013, f.z + 0.03), V3(0.085, 0.013, 0.17), Stuff.plate) }
      let f = track { $0.at[Bone.foot(0)] }[0], back = ex.from == .behind; beam(V3(-abs(f.x), floorY - 0.02, f.z), V3(abs(f.x), floorY - 0.02, f.z), 0.012)
      let h = track { ($0.at[Bone.held(0)] + $0.at[Bone.held(1)]) / 2 }[0], long: Float = back ? 1.75 : 2.25; beam(V3(0, floorY - 0.02, f.z), V3(0, floorY - 0.02, h.z + (back ? -1 : 1) * sqrt(max(0.4, long * long - pow(h.y - floorY, 2)))), 0.014)
    }
    if e.contains(.squatStand) {
      // A plate to stand on, a roller over the ankles and a pad behind the calves.
      let f = track { ($0.at[Bone.foot(0)] + $0.at[Bone.foot(1)]) / 2 }[0], k = track { ($0.at[Bone.shin(0)] + $0.at[Bone.shin(1)]) / 2 }[0], c = mix(f, k, 0.62), r = girth(rig, Bone.shin(0), Bone.foot(0), 0.38)
      box(V3(0, floorY - 0.014, f.z), V3(0.34, 0.014, 0.34), Stuff.plate); roller(V3(0, f.y + 0.10, f.z + 0.125), 0.24); roller(V3(0, c.y, c.z - r - 0.05), 0.24)
      for x: Float in [-0.27, 0.27] { beam(V3(x, floorY, f.z + 0.125), V3(x, f.y + 0.13, f.z + 0.125), 0.018); beam(V3(x, floorY, f.z - 0.16), V3(x, c.y + 0.03, c.z - r - 0.05), 0.022) }
    }
    if e.contains(.rack) {
      // The bar lies on the two pins at its lowest.
      let b = track { $0.at[Bone.bar] }, y = b.map(\.y).min()! - 0.036, z = b.min { $0.y < $1.y }!.z, top = max(floorY + 2.15, b.map(\.y).max()! + 0.25), x: Float = 0.655
      for m: Float in [-1, 1] { for q: Float in [-0.36, 0.36] { beam(V3(x * m, floorY + 0.03, z + q), V3(x * m, top, z + q), 0.028) }
        beam(V3(x * m, floorY + 0.03, z - 0.42), V3(x * m, floorY + 0.03, z + 0.42), 0.03); beam(V3(x * m, top, z - 0.388), V3(x * m, top, z + 0.388), 0.028); tube([V3(x * m, y, z - 0.42), V3(x * m, y, z + 0.42)], 0.019, Stuff.band) }
      let back: Float = abs(ex.pictures.yaw) > 90 || ex.body == .lying ? 0.36 : -0.36; beam(V3(-x, top, z + back), V3(x, top, z + back), 0.026)
    }
    if e.contains(.headBench) { rig.solve(ex.last); let r = rig.turn[Bone.head], p = rig.at[Bone.head] + r * V3(0, 0.115, 0.095); inclineAhead(V3(0, p.y - 0.012, p.z - 0.01), V3(0, -0.82, 0.57).unit) }
    if e.contains(.armBench) { rig.solve(0); let s = used[0], a = rig.at[Bone.upperArm(s)], b = rig.at[Bone.forearm(s)], d = V3(0, (b - a).y, (b - a).z).unit, n = V3(0, d.z, -d.y); inclineAhead(a + d * 0.10 - n * 0.072, d) }
    if e.contains(.slider) {
      let m = (0..<2).map { s in let l = track { $0.at[Bone.foot(s)] }; return simd_distance(l[0], l.last!) }, s = m[0] > m[1] ? 0 : 1
      part(rig, { (.about(forward, 90), V3($0.at[Bone.foot(s)].x, floorY + 0.008, $0.at[Bone.foot(s)].z - 0.02)) }) { q, b in q.turned([(-0.012, 0), (-0.012, 0.125), (0.004, 0.125), (0.008, 0.115), (0.008, 0)], Stuff.ball, b) }
    }
    if e.contains(.waistBand) { let z = track { $0.at[Bone.foot(0)] }.map(\.z).min()! - 0.45, p = V3(0, floorY + 0.75, z); hipBand(rig, p, behind: true); beam(V3(0, floorY + 0.03, z - 0.04), V3(0, floorY + 1.2, z - 0.04), 0.03); sill(V3(0, 0, z - 0.04), right, 0.24); sill(V3(0, 0, z - 0.04), forward, 0.24) }
    if e.contains(.bellOnFloor) { let z = track { ($0.at[Bone.hand(0)] + $0.at[Bone.hand(1)]) / 2 }[0].z, y = floorY + 0.235; tube([V3(0, y - 0.10, z - 0.062), V3(0, y - 0.03, z - 0.058), V3(0, y, z - 0.035), V3(0, y, z + 0.035), V3(0, y - 0.03, z + 0.058), V3(0, y - 0.10, z + 0.062)], 0.0155, Stuff.steel); ball(V3(0, y - 0.13, z), 0.105, Stuff.bell) }
    if e.contains(.twoSteps) {
      let g = ex.positions.map { $0.grip ?? ex.grip }.max()!, h = ex.positions.map { max($0.arms[0].up, $0.arms[1].up) }.max()!, z = track { ($0.at[Bone.hand(0)] + $0.at[Bone.hand(1)]) / 2 }[0].z
      for m: Float in [-1, 1] { box(V3((rig.shoulderHalf * g + 0.02) * m, floorY + h / 2, z + 0.04), V3(0.12, h / 2, 0.18), Stuff.wood, round: 0.012) }
    }
    if e.contains(.wallSide) { let s = used.first ?? 1, x = track { $0.at[Bone.hand(s)] }.map { abs($0.x) }.max()!, m: Float = s == 0 ? 1 : -1; box(V3((x + 0.055) * m, floorY + 1.15, 0.05), V3(0.02, 1.15, 0.6), Stuff.wall) }
    if e.contains(.partnerTowel) {
      for s in 0..<2 { link(rig, 0.018, Stuff.band, { $0.at[Bone.held(s)] }, { r in guard let q = r.partner else { return r.at[Bone.held(s)] + V3(0, 0, -0.3) }; q.rig.solve(r.now / max(1, r.ex.last) * q.rig.ex.last); return q.turn * q.rig.at[Bone.held(s)] + q.at }) }
    }
    if e.contains(.slings) {
      // Two padded slings on a high bar; the upper arms lie in them.
      let y = rig.barY + 0.42, x = track { $0.at[Bone.forearm(0)] }[0].x; tube([V3(-0.75, y, 0), V3(0.75, y, 0)], 0.0165, Stuff.steel); for q: Float in [-0.75, 0.75] { beam(V3(q, y + 0.03, 0), V3(q, floorY + 0.03, 0), 0.026); sill(V3(q, 0, 0), forward, 0.22) }
      for s in 0..<2 { let m: Float = s == 0 ? 1 : -1, hang = V3(x * m, y, 0), c: (Rig) -> V3 = { mix($0.at[Bone.upperArm(s)], $0.at[Bone.forearm(s)], 0.66) }, ax: (Rig) -> V3 = { ($0.at[Bone.forearm(s)] - $0.at[Bone.upperArm(s)]).unit }
        // The sling goes under the arm and up on both sides of it.
        part(rig, { let d = ax($0), u = up.off(d).unit; return (Rot(simd_cross(d, u), d, u), c($0)) }) { q, b in q.arc(0.088, 0.088, 180, 360, 0.085, 0.009, Stuff.rubber, b) }
        for k: Float in [-1, 1] { strap(rig, 0.03, 0.005, Stuff.rubber, { let d = ax($0), u = up.off(d).unit; return c($0) + simd_cross(d, u) * (0.088 * k) }, { _ in hang + V3(0.01 * k, 0, 0) }, { ax($0) }) }
        turned([(hang.x - 0.03, 0), (hang.x - 0.03, 0.026), (hang.x + 0.03, 0.026), (hang.x + 0.03, 0)], Stuff.rubber, Bone.world); for i in v.count - 98 * 3..<v.count { v[i].p.y += hang.y; v[i].p.z += hang.z }
      }
    }
    if e.contains(.tireOnFloor) {
      rig.solve(ex.last); let f = (0..<2).reduce(V3.zero) { $0 + rig.at[Bone.hand($1)] } / 2, g = (0..<2).reduce(V3.zero) { $0 + rig.at[Bone.forearm($1)] } / 2, h = f + (f - g).unit * 0.70, n = v.count, z = max(h.z + 0.20, rig.at[Bone.foot(0)].z + 0.72)
      turned([(-0.13, 0.22), (-0.13, 0.36), (-0.10, 0.42), (0.10, 0.42), (0.13, 0.36), (0.13, 0.22), (-0.13, 0.22)], Stuff.plate, Bone.world, sides: 72); for i in n..<v.count { let q = v[i].p, k = v[i].n; v[i].p = V3(q.y, q.x + floorY + 0.13, q.z + z); v[i].n = V3(k.y, k.x, k.z); v[i].rest = v[i].p }
    }
    if e.contains(.rollerKnees) { part(rig, { r in let k = (r.at[Bone.shin(0)] + r.at[Bone.shin(1)]) / 2, h = r.hips, f = (r.at[Bone.foot(0)] + r.at[Bone.foot(1)]) / 2; return (.none, k + ((h - k).unit + (f - k).unit).unit * 0.185) }) { m, b in m.turned([(-0.30, 0), (-0.30, 0.073), (-0.293, 0.08), (0.293, 0.08), (0.30, 0.073), (0.30, 0)], Stuff.ball, b) } }
  }

  // ---- machines ----
  mutating func special(_ rig: Rig, _ kind: Special, _ hips: V3, _ column: Float?) {
    let ex = rig.ex, a = Stuff.arm, used = (0..<2).filter { ex.hands($0) }; func track(_ q: (Rig) -> V3) -> [V3] { ex.moments.map { rig.solve($0); return q(rig) } }
    func side(_ s: Int) -> Float { s == 0 ? 1 : -1 }
    func feet(_ r: Rig) -> V3 { (r.at[Bone.foot(0)] + r.at[Bone.foot(1)]) / 2 }; func knees(_ r: Rig) -> V3 { (r.at[Bone.shin(0)] + r.at[Bone.shin(1)]) / 2 }
    /// How far a part of the body is from the hips along the trunk's own front and back.
    func trunk(_ front: Bool) -> Float { rig.solve(0); let r = rig.turn[Bone.chest], h = rig.hips, l = v.filter { $0.tag < 22 && [Bone.pelvis, Bone.spine, Bone.chest].contains($0.bone.x) }.map { q -> Float in var p = V3.zero; for k in 0..<3 where q.weight[k] > 0 { p += rig.skin(q.bone[k], q.p) * q.weight[k] }; return (r.transpose * (p - h)).z }; return front ? l.max()! : l.min()! }
    if kind.gripped { grips(rig, used) }
    switch kind {
    case .pendulum:
      let depth = trunk(false) + 0.012, sled: (Rig) -> (Rot, V3) = { ($0.turn[Bone.chest], V3(0, $0.hips.y, $0.hips.z)) }, pad: (Rig) -> V3 = { let (r, h) = sled($0); return h + r * V3(0, 0.30, depth - 0.09) }
      part(rig, sled) { m, b in m.cushion(V3(0, 0.30, depth), 0.16, 0.36, .lean(90), b); m.box(V3(0, 0.32, depth - 0.10), V3(0.24, 0.05, 0.025), a, bone: b) }
      for s in 0..<2 { let m = side(s), top: (Rig) -> V3 = { r in r.at[Bone.clavicle(s)] * 0.25 + r.at[Bone.upperArm(s)] * 0.75 + r.turn[Bone.chest] * V3(0, 0.092, 0.01) }
        part(rig, { ($0.turn[Bone.chest], top($0)) }) { q, b in q.box(.zero, V3(0.05, 0.026, 0.062), Stuff.pad, round: 0.024, bone: b) }
        link(rig, 0.017, a, { top($0) + $0.turn[Bone.chest] * V3(0, 0.03, -0.04) }, { let (r, h) = sled($0); return h + r * V3(0.16 * m, 0.62, depth - 0.09) }) }
      // The arm turns at a point behind, as far from the pad at the bottom as at the top.
      let q = track(pad), way = q.last! - q[0]; var n = V3(0, way.z, -way.y).unit; if n.z > 0 { n = -n }; let mid = (q[0] + q.last!) / 2, p = mid + n * 0.95
      for x: Float in [-0.13, 0.13] { link(rig, 0.024, a, { _ in p + V3(x, 0, 0) }, { pad($0) + V3(x, 0, 0) }) }; hinge(p, 0.06, 0.34)
      for m: Float in [-1, 1] { loaded(rig, 0.17) { mix(p, pad($0), 0.55) + V3(0.26 * m, 0, 0) }; beam(p + V3(0.19 * m, 0, 0), V3(0.19 * m, floorY + 0.03, p.z - 0.10), 0.026); beam(p + V3(0.19 * m, 0, 0), V3(0.19 * m, floorY + 0.03, p.z + 0.35), 0.022) }
      part(rig, { (.none, mix(p, pad($0), 0.55)) }) { m, b in m.tube([V3(-0.32, 0, 0), V3(0.32, 0, 0)], 0.02, Stuff.steel, b) }
      let f = track(feet)[0]; for x: Float in [-0.19, 0.19] { beam(V3(x, floorY + 0.03, p.z - 0.12), V3(x, floorY + 0.03, f.z), 0.026) }; box(V3(0, floorY - 0.012, f.z + 0.03), V3(0.34, 0.013, 0.24), Stuff.plate)
    case .lyingSled:
      let y = -0.115 as Float, f = track(feet)[0], h = track { $0.hips }, wall = f.z + (rig.turn[Bone.foot(0)] * V3(0, -0.10, 0)).z + 0.012, head = h.map(\.z).min()! - 1.10, rail = hips.y + y - 0.13
      part(rig, { (.none, V3(0, $0.hips.y, $0.hips.z)) }) { m, b in m.cushion(V3(0, y, -0.44), 0.17, 0.66, .none, b); m.box(V3(0, y - 0.10, -0.5), V3(0.21, 0.02, 0.56), a, bone: b)
        for x: Float in [-0.13, 0.13] { m.box(V3(x, y + 0.10, -0.70), V3(0.045, 0.085, 0.032), Stuff.pad, round: 0.026, bone: b) } }
      for x: Float in [-0.19, 0.19] { beam(V3(x, rail, wall - 0.02), V3(x, rail, head), 0.024); for z in [wall - 0.05, head + 0.05] { beam(V3(x, rail, z), V3(x, floorY + 0.03, z), 0.024) } }
      for z in [wall - 0.05, head + 0.05] { sill(V3(0, 0, z), right, 0.26) }
      let r = ex.positions.contains { $0.legs[0].toes != nil } ? Rot.none : .none; box(V3(0, f.y + 0.03, wall), V3(0.30, 0.24, 0.014), Stuff.plate, turn: r); for x: Float in [-0.19, 0.19] { beam(V3(x, rail, wall + 0.035), V3(x, f.y + 0.2, wall + 0.035), 0.022) }
      let z0 = h[0].z; tower(rig, V3(0, 0, wall + 0.10), forward, floorY + 1.25) { abs($0.hips.z - z0) * 0.8 }
    case .rotaryCalf:
      // The plate turns at the ankle, not somewhere below.
      let p = track(feet)[0]; part(rig, { ($0.turn[Bone.foot(0)] * Rot.about(up, 0), feet($0)) }) { m, b in m.box(V3(0, -0.098, 0.10), V3(0.27, 0.014, 0.13), Stuff.plate, bone: b); for x: Float in [-0.29, 0.29] { m.beam(V3(x, -0.10, 0.12), V3(x, 0.0, 0), 0.02, a, b) } }
      for x: Float in [-0.29, 0.29] { hinge(p + V3(x, 0, 0), 0.045, 0.05); beam(V3(x * 1.1, p.y, p.z), V3(x * 1.1, floorY + 0.03, p.z), 0.024) }; sill(V3(0, 0, p.z), right, 0.36); beam(V3(0, floorY + 0.03, hips.z), V3(0, floorY + 0.03, p.z), 0.029)
    case .donkey:
      // The loaded pad lies on the small of the back and the hips; the forearms rest in front.
      let w = girdle(rig, 0.08).back, pad: (Rig) -> V3 = { $0.hips + $0.turn[Bone.pelvis] * V3(0, 0.09, w - 0.012) }; part(rig, { ($0.turn[Bone.pelvis], pad($0)) }) { m, b in m.cushion(.zero, 0.19, 0.12, .lean(90), b) }
      let e = track(pad), z = hips.z - 0.62, p = V3(0, e[0].y + 0.03, z), low = e[0].y; for x: Float in [-0.13, 0.13] { link(rig, 0.022, a, { _ in p + V3(x, 0, 0) }, { pad($0) + $0.turn[Bone.pelvis] * V3(x, 0, -0.075) }) }; hinge(p, 0.055, 0.34)
      tower(rig, V3(0, 0, z), -forward, max(floorY + 1.62, p.y + 0.12)) { (pad($0).y - low) * 2.2 }
      let q = track { ($0.at[Bone.forearm(0)] + $0.at[Bone.forearm(1)] + $0.at[Bone.hand(0)] + $0.at[Bone.hand(1)]) / 4 }, c = V3(0, q.map(\.y).min()! - 0.055, q[0].z); cushion(c, 0.30, 0.17); beam(c - V3(0, 0.08, 0), V3(0, floorY + 0.03, c.z), 0.03); sill(V3(0, 0, c.z), right, 0.26); beam(V3(0, floorY + 0.03, c.z), V3(0, floorY + 0.03, z), 0.029)
    case .kneelingCurl:
      let s = ex.positions[0].legs[0].knees != ex.positions.last!.legs[0].knees ? 0 : 1, m = side(s); rig.solve(0); let k = rig.at[Bone.shin(1 - s)], w = rig.at[Bone.shin(s)], th = rig.at[Bone.thigh(s)], hand = (rig.at[Bone.forearm(0)] + rig.at[Bone.forearm(1)] + rig.at[Bone.hand(0)] + rig.at[Bone.hand(1)]) / 4
      cushion(V3(k.x, k.y - 0.07, k.z - 0.12), 0.095, 0.24); beam(V3(k.x, k.y - 0.15, k.z - 0.05), V3(k.x, floorY + 0.03, k.z - 0.05), 0.028)
      let d = (w - th).unit, n = V3(0, -d.z, d.y).unit * -1, t = mix(th, w, 0.72) + n * (girth(rig, Bone.thigh(s), Bone.shin(s), 0.72) + 0.002); cushion(t, 0.10, 0.12, .match(up, forward, -n, d)); cushion(V3(0, hand.y - 0.055, hand.z), 0.26, 0.15)
      let front = V3(0, floorY + 0.03, hand.z); beam(V3(0, hand.y - 0.13, hand.z), front, 0.03); beam(V3(w.x, t.y, t.z + 0.08), V3(w.x, t.y, hand.z), 0.024); beam(V3(w.x, t.y, hand.z), V3(0, t.y, hand.z), 0.024); beam(V3(k.x, floorY + 0.03, k.z - 0.05), V3(k.x, floorY + 0.03, hand.z), 0.028); sill(V3(0, 0, k.z - 0.05), right, 0.26); sill(front, right, 0.26)
      let e: (Rig) -> V3 = { r in let k = r.at[Bone.shin(s)], f = r.at[Bone.foot(s)]; return f + (k - f).unit * 0.10 - r.turn[Bone.shin(s)] * V3(0, 0, 0.105) }, x = w.x + m * 0.155; part(rig, { (.none, e($0)) }) { q, b in q.roller(.zero, 0.115, b) }
      link(rig, 0.022, a, { _ in V3(x, w.y, w.z) }, { V3(x, e($0).y, e($0).z) }); link(rig, 0.016, a, { V3(x, e($0).y, e($0).z) }, e); hinge(V3(x, w.y, w.z), 0.055, 0.06); beam(V3(x, w.y, w.z), V3(x, t.y, t.z + 0.10), 0.022); beam(V3(x, t.y, t.z + 0.10), V3(w.x, t.y, t.z + 0.10), 0.022)
      let from = e(rig); tower(rig, V3(0, 0, hand.z + 0.22), forward, floorY + 1.45) { simd_distance(e($0), from) * 0.5 }; beam(front, V3(0, floorY + 0.03, hand.z + 0.22), 0.028)
    case .reverseHyper:
      // A high table for the belly and the chest; under it a pendulum with the ankles in its strap.
      let y = hips.y - 0.115, z = hips.z + 0.40; cushion(V3(0, y, z), 0.19, 0.40); for x: Float in [-0.17, 0.17] { for q: Float in [0.06, 0.72] { beam(V3(x, y - 0.08, hips.z + q), V3(x * 1.35, floorY + 0.03, hips.z + q), 0.026) }; beam(V3(x * 1.35, floorY + 0.03, hips.z - 0.12), V3(x * 1.35, floorY + 0.03, hips.z + 0.86), 0.028); beam(V3(x, y - 0.095, hips.z + 0.03), V3(x, y - 0.095, hips.z + 0.76), 0.022) }
      let hand = track { ($0.at[Bone.held(0)] + $0.at[Bone.held(1)]) / 2 }[0]; for s in used { rig.solve(0); let q = rig.at[Bone.held(s)]; beam(V3(q.x, q.y, q.z), V3(0.17 * side(s), y - 0.095, min(hand.z, hips.z + 0.76)), 0.018) }
      let p = V3(0, y - 0.20, hips.z + 0.06), e: (Rig) -> V3 = { feet($0) + $0.turn[Bone.shin(0)] * V3(0, 0.08, -0.07) }; for x: Float in [-0.10, 0.10] { link(rig, 0.02, a, { _ in p + V3(x, 0, 0) }, { e($0) + V3(x, 0, 0) }) }; hinge(p, 0.05, 0.42); part(rig, { (.none, e($0)) }) { m, b in m.roller(.zero, 0.22, b) }
      for m: Float in [-1, 1] { loaded(rig, 0.15) { mix(p, e($0), 0.62) + V3(0.29 * m, 0, 0) } }; part(rig, { (.none, mix(p, e($0), 0.62)) }) { m, b in m.tube([V3(-0.35, 0, 0), V3(0.35, 0, 0)], 0.018, Stuff.steel, b) }
    case .torso:
      // The knees turn on a round pad; chest and arms stay on the frame.
      part(rig, { let q = $0.turn[Bone.pelvis] * right; return (.about(up, atan2(-q.z, q.x) * 180 / .pi) * Rot.about(forward, 90), V3(0, ex.positions[0].legs[0].hips == nil ? rig.top : rig.top, -0.10)) }) { m, b in m.turned([(-0.055, 0), (-0.055, 0.28), (-0.04, 0.30), (-0.014, 0.30), (0, 0.285), (0, 0)], Stuff.pad, b); m.turned([(-0.085, 0), (-0.085, 0.24), (-0.055, 0.24)], a, b) }
      beam(V3(0, rig.top - 0.08, -0.10), V3(0, floorY + 0.03, -0.10), 0.05); let c = chestPad(rig), z = c.z + 0.16, h = track { ($0.at[Bone.held(0)] + $0.at[Bone.held(1)]) / 2 }[0]; cushion(c, 0.15, 0.16, .lean(-90))
      beam(c + V3(0, 0, 0.07), V3(0, c.y, z), 0.024); for s in used { rig.solve(0); let q = rig.at[Bone.held(s)]; beam(q, V3(q.x, q.y, z), 0.018); beam(V3(q.x, q.y, z), V3(0, h.y, z), 0.022) }
      tower(rig, V3(0, 0, z + 0.02), forward, floorY + 1.75) { abs(atan2(($0.turn[Bone.pelvis] * right).z, ($0.turn[Bone.pelvis] * right).x) + rad(ex.positions[0].turned)) * 0.14 }; beam(V3(0, floorY + 0.03, -0.10), V3(0, floorY + 0.03, z), 0.029); sill(V3(0, 0, -0.10), right, 0.26)
    case .armBike:
      let l = track { ($0.at[Bone.held(0)] + $0.at[Bone.held(1)]) / 2 }, hub = l.reduce(V3.zero, +) / Float(l.count), c = V3(0, hub.y, hub.z), k = v.count; turned([(-0.055, 0), (-0.055, 0.16), (-0.045, 0.175), (0.045, 0.175), (0.055, 0.16), (0.055, 0)], Stuff.plate, Bone.world, sides: 72); for i in k..<v.count { v[i].p += c }
      for s in 0..<2 { let x = 0.085 * side(s); link(rig, 0.017, a, { _ in c + V3(x, 0, 0) }, { V3(x, $0.at[Bone.held(s)].y, $0.at[Bone.held(s)].z) }); link(rig, 0.014, a, { V3(x, $0.at[Bone.held(s)].y, $0.at[Bone.held(s)].z) }, { $0.at[Bone.held(s)] }) }; hinge(c, 0.045, 0.20)
      let foot = V3(0, floorY + 0.03, max(c.z + 0.16, track { $0.at[Bone.shin(0)] }[0].z + 0.16)); beam(V3(0, c.y, c.z), V3(0, c.y - 0.12, foot.z), 0.03); beam(V3(0, c.y - 0.12, foot.z), foot, 0.034); sill(foot, right, 0.26); beam(foot, V3(0, floorY + 0.03, hips.z), 0.029); box(V3(0, c.y + 0.23, c.z + 0.04), V3(0.09, 0.05, 0.014), Stuff.stack, turn: .lean(-25)); beam(V3(0, c.y + 0.10, c.z + 0.03), V3(0, c.y + 0.21, c.z + 0.045), 0.012)
    case .pullover:
      // The bar and the pads for the elbows go round the shoulders.
      rig.solve(0); let sh = (rig.at[Bone.upperArm(0)] + rig.at[Bone.upperArm(1)]) / 2, p = V3(0.37, sh.y, sh.z), z = column ?? hips.z - 0.5, bar: (Rig) -> V3 = { ($0.at[Bone.held(0)] + $0.at[Bone.held(1)]) / 2 }
      for s in 0..<2 { let m = side(s), o = V3(p.x * m, p.y, p.z), e: (Rig) -> V3 = { V3(o.x, bar($0).y, bar($0).z) }, el: (Rig) -> V3 = { r in let b = r.at[Bone.forearm(s)], d = (b - r.at[Bone.upperArm(s)]).unit; return b - d * 0.05 - (r.at[Bone.hand(s)] - b).off(d).unit * 0.075 }
        link(rig, 0.022, a, { _ in o }, e); link(rig, 0.017, a, e, { $0.at[Bone.held(s)] }); hinge(o, 0.055, 0.05); beam(o, V3(o.x, o.y, z), 0.024); beam(V3(o.x, o.y, z), V3(0, o.y, z), 0.024)
        part(rig, { r in let b = r.at[Bone.forearm(s)], d = (b - r.at[Bone.upperArm(s)]).unit; return (.match(up, right, d, right), el(r)) }) { q, b in q.box(.zero, V3(0.055, 0.075, 0.024), Stuff.pad, round: 0.022, bone: b) }; link(rig, 0.014, a, el) { r in let q = el(r), w = o + (e(r) - o).unit * max(0.1, simd_dot(q - o, (e(r) - o).unit)); return V3(o.x, w.y, w.z) } }
    case .chestPress:
      let depth = trunk(false) + 0.012; rig.solve(0); let r = rig.turn[Bone.chest], h = rig.hips, c = h + r * V3(0, 0.34, depth), back = c - r * V3(0, 0, 0.11), z = back.z - 0.10, y = rig.at[Bone.head].y + 0.18; cushion(c, 0.16, 0.36, r * .lean(90)); beam(V3(0, floorY + 0.03, z), V3(0, y, z), 0.032); for q: Float in [-0.2, 0.2] { let k = back + r * V3(0, q, 0); beam(k, V3(0, k.y, z), 0.022) }
      let f = track(feet)[0]; box(V3(0, floorY - 0.013, f.z), V3(0.36, 0.013, 0.36), Stuff.plate); beam(V3(0, floorY + 0.03, z), V3(0, floorY + 0.03, z - 0.40), 0.03); sill(V3(0, 0, z), right, 0.42); sill(V3(0, 0, z - 0.40), right, 0.30)
      let x = track { $0.at[Bone.held(0)] }.map(\.x).max()! + 0.04, ph = V3(x, y, z + 0.06); beam(V3(-x, y, z), V3(x, y, z), 0.026)
      for s in used { let m = side(s), o = V3(x * m, ph.y, ph.z), e: (Rig) -> V3 = { V3(o.x, $0.at[Bone.held(s)].y, $0.at[Bone.held(s)].z) }; link(rig, 0.024, a, { _ in o }, e); link(rig, 0.018, a, e, { $0.at[Bone.held(s)] }); hinge(o, 0.055, 0.06); loaded(rig, 0.13) { mix(o, e($0), 0.22) + V3(0.075 * m, 0, 0) } }
    case .shrug:
      let z = hips.z - 0.50; for s in 0..<2 { let m = side(s), top: (Rig) -> V3 = { $0.at[Bone.clavicle(s)] * 0.35 + $0.at[Bone.upperArm(s)] * 0.65 + V3(0, 0.112, -0.005) }, e = track(top), o = V3(e[0].x, e[0].y + 0.03, z)
        part(rig, { (.about(forward, -12 * m), top($0)) }) { q, b in q.box(.zero, V3(0.062, 0.028, 0.085), Stuff.pad, round: 0.026, bone: b) }; link(rig, 0.022, a, { _ in o }) { top($0) + V3(0, 0.032, 0.03) }; hinge(o, 0.05, 0.06); beam(V3(0, o.y, z), o, 0.026) }
      let y = track { $0.at[Bone.clavicle(0)] }.map(\.y); tower(rig, V3(0, 0, z), -forward, floorY + 1.75) { ($0.at[Bone.clavicle(0)].y + $0.at[Bone.upperArm(0)].y - 2 * y[0]) * 1.6 + 0.0 }; beam(V3(0, floorY + 0.03, z), V3(0, floorY + 0.03, hips.z + 0.1), 0.028)
    case .gluteHam:
      let y = rig.top, k = v.count, f = track(feet)[0]; turned([(-0.24, 0), (-0.24, 0.15), (-0.225, 0.165), (0.225, 0.165), (0.24, 0.15), (0.24, 0)], Stuff.pad, Bone.world, sides: 64); for i in k..<v.count { v[i].p += V3(0, y - 0.165, 0.045) }
      roller(f + V3(0, 0.13, 0.03), 0.24); roller(f + V3(0, -0.10, 0.05), 0.24); box(V3(0, f.y - 0.03, f.z - 0.12), V3(0.24, 0.17, 0.013), Stuff.plate)
      for x: Float in [-0.21, 0.21] { beam(V3(x, y - 0.18, 0.045), V3(x, floorY + 0.03, 0.045), 0.028) }; beam(V3(0, f.y + 0.13, f.z - 0.155), V3(0, floorY + 0.03, f.z - 0.155), 0.032); for q: Float in [0.13, -0.10] { beam(V3(0.25, f.y + q, f.z + 0.04), V3(0.25, f.y + q, f.z - 0.155), 0.016); beam(V3(0, f.y + q, f.z - 0.155), V3(0.25, f.y + q, f.z - 0.155), 0.016) }
      beam(V3(0, floorY + 0.03, 0.2), V3(0, floorY + 0.03, f.z - 0.2), 0.03); sill(V3(0, 0, 0.045), right, 0.30); sill(V3(0, 0, f.z - 0.155), right, 0.26)
    case .kneelingPulldown:
      let y = rig.top, f = track(feet)[0], z = f.z - 0.42; cushion(V3(0, y, -0.10), 0.19, 0.24); beam(V3(0, y - 0.08, -0.08), V3(0, floorY + 0.03, -0.08), 0.034); roller(V3(0, f.y + 0.115, f.z + 0.09), 0.25); beam(V3(0, f.y + 0.10, f.z + 0.09), V3(0, floorY + 0.03, f.z + 0.09), 0.024)
      beam(V3(0, floorY + 0.03, 0), V3(0, floorY + 0.03, z), 0.03); sill(V3(0, 0, 0.02), right, 0.26); let top = floorY + 2.35; tower(rig, V3(0, 0, z), -forward, top) { _ in 0 }; beam(V3(0, top, z), V3(0, top, f.z + 0.12), 0.028); wheel(V3(0, top - 0.07, f.z + 0.10), right, 0.05); tube([V3(0, top - 0.10, f.z + 0.15), V3(0, top - 0.24, f.z + 0.15)], 0.0065, Stuff.steel)
      tube([V3(-0.6, top - 0.31, f.z + 0.15), V3(-0.44, top - 0.25, f.z + 0.15), V3(0.44, top - 0.25, f.z + 0.15), V3(0.6, top - 0.31, f.z + 0.15)], 0.0165, a)
    case .ski:
      let f = track(feet)[0], z = f.z + 0.80, top = floorY + 2.32; beam(V3(0, floorY + 0.03, z), V3(0, top, z), 0.045, Stuff.stack); box(V3(0, floorY - 0.014, (f.z + z) / 2 - 0.06), V3(0.30, 0.014, (z - f.z) / 2 + 0.26), Stuff.plate)
      let k = v.count; turned([(-0.075, 0), (-0.075, 0.17), (-0.06, 0.19), (0.06, 0.19), (0.075, 0.17), (0.075, 0)], Stuff.stack, Bone.world, sides: 72); turned([(-0.08, 0), (-0.08, 0.10), (0.08, 0.10), (0.08, 0)], a, Bone.world); for i in k..<v.count { v[i].p += V3(0, top - 0.10, z + 0.03) }
      box(V3(0, floorY + 1.55, z - 0.07), V3(0.085, 0.075, 0.015), Stuff.wall, turn: .lean(12)); box(V3(0, floorY + 1.55, z - 0.05), V3(0.095, 0.085, 0.012), Stuff.stack, turn: .lean(12)); beam(V3(-0.17, top - 0.06, z - 0.09), V3(0.17, top - 0.06, z - 0.09), 0.022)
      for s in used { let p = V3(0.16 * side(s), top - 0.08, z - 0.10); wheel(p, right, 0.035); link(rig, 0.0075, Stuff.rubber, { _ in p + V3(0, -0.02, -0.02) }, { $0.at[Bone.held(s)] }) }
    case .levers:
      // An arm on each side, hinged low in front, with the plates on it.
      let l = track { ($0.at[Bone.held(0)] + $0.at[Bone.held(1)]) / 2 }, z = l.map(\.z).max()! + 0.95, y = floorY + 0.42, x = track { $0.at[Bone.held(0)] }.map(\.x).max()! + 0.07
      for s in used { let m = side(s), o = V3(x * m, y, z), e: (Rig) -> V3 = { V3(o.x, $0.at[Bone.held(s)].y, $0.at[Bone.held(s)].z) }; link(rig, 0.024, a, { _ in o }, e); link(rig, 0.018, a, e, { $0.at[Bone.held(s)] }); hinge(o, 0.055, 0.06); loaded(rig, 0.20) { mix(o, e($0), 0.62) + V3(0.085 * m, 0, 0) }; beam(o, V3(o.x, floorY + 0.03, z), 0.028); beam(V3(o.x, floorY + 0.03, z), V3(o.x, floorY + 0.03, l[0].z - 0.3), 0.028) }
      beam(V3(-x, floorY + 0.03, z), V3(x, floorY + 0.03, z), 0.028); let f = track(feet)[0]; box(V3(0, floorY - 0.013, f.z + 0.03), V3(x - 0.03, 0.013, 0.28), Stuff.plate)
    case .gripper:
      // Two bars, one fixed and one that the fingers pull to it.
      let e: (Rig) -> V3 = { ($0.at[Bone.held(0)] + $0.at[Bone.held(1)]) / 2 }, c = track(e).last!, f: (Rig) -> V3 = { r in (r.at[Bone.hand(0)] - r.at[Bone.forearm(0)] + r.at[Bone.hand(1)] - r.at[Bone.forearm(1)]).unit }; rig.solve(ex.last); let d = f(rig), w = track { $0.at[Bone.held(0)] }[0].x + 0.10
      tube([c - V3(w, 0, 0), c + V3(w, 0, 0)], 0.018, Stuff.rubber); let move: (Rig) -> V3 = { r in c + d * (r.ex.at(r.now).arms[used[0]].open ? 0.10 : 0.042) }; part(rig, { (.none, move($0)) }) { m, b in m.tube([V3(-w, 0, 0), V3(w, 0, 0)], 0.018, Stuff.rubber, b) }
      let z = c.z + 0.24; for x in [-w, w] { beam(c + V3(x, 0, 0), V3(x, c.y - 0.02, z), 0.02); part(rig, { (.none, move($0) + V3(x * 1.08, 0, 0)) }) { m, b in m.box(V3(0, 0, 0.06), V3(0.012, 0.014, 0.08), a, bone: b) } }; beam(V3(-w, c.y - 0.02, z), V3(w, c.y - 0.02, z), 0.024); let q = (rig.ex.last)
      _ = q; tower(rig, V3(0, 0, z), forward, floorY + 1.3) { $0.ex.at($0.now).arms[used[0]].open ? 0 : 0.10 }; beam(V3(0, floorY + 0.03, hips.z), V3(0, floorY + 0.03, z), 0.029)
    }
  }
}
