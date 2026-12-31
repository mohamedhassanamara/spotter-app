import Foundation
import simd

/// Benches, cable stations and machines. Pads are fitted to the body that lies on them, everything stands on one frame, and what moves has its own colour.
extension Mesh {
  // ---- pieces ----
  /// A square beam from point to point.
  mutating func beam(_ a: V3, _ b: V3, _ w: Float = 0.027, _ tag: Int = Stuff.frame, _ bone: Int = Bone.world) {
    let d = b - a; if simd_length(d) < 0.01 { return }
    box((a + b) / 2, V3(w, simd_length(d) / 2, w), tag, round: 0.007, turn: .match(up, right, d, abs(d.unit.x) > 0.9 ? forward : right), bone: bone)
  }
  /// A foot of a frame: a beam across on the floor with rubber ends.
  mutating func sill(_ at: V3, _ across: V3 = right, _ half: Float = 0.25) {
    let c = V3(at.x, floorY + 0.03, at.z); beam(c - across * half, c + across * half, 0.03)
    for m: Float in [-1, 1] { let e = c + across * (half * m); beam(e - across * 0.025, e + across * 0.025, 0.036, Stuff.rubber) }
  }
  /// A cushion on its board. `at` is the middle of its surface; the body lies on the local up side.
  mutating func cushion(_ at: V3, _ wide: Float, _ long: Float, _ r: Rot = .none, _ bone: Int = Bone.world, thick: Float = 0.034) {
    box(at - r * V3(0, thick, 0), V3(wide, thick, long), Stuff.pad, round: thick * 0.85, turn: r, bone: bone)
    box(at - r * V3(0, thick * 2 + 0.006, 0), V3(wide * 0.84, 0.012, long * 0.93), Stuff.stack, round: 0.004, turn: r, bone: bone)
  }
  /// The round cover of a hinge, seen from the side.
  mutating func hinge(_ at: V3, _ r: Float = 0.05, _ wide: Float = 0.05, _ axis: V3 = right) {
    let n = v.count, m = Rot.match(right, up, axis, abs(axis.y) > 0.9 ? forward : up); turned([(-wide / 2, 0), (-wide / 2, r - 0.006), (-wide / 2 + 0.006, r), (wide / 2 - 0.006, r), (wide / 2, r - 0.006), (wide / 2, 0)], Stuff.arm, Bone.world, sides: 40)
    for i in n..<v.count { v[i].p = at + m * v[i].p; v[i].n = m * v[i].n; v[i].rest = v[i].p }
  }
  /// The least that `f` says of the skin on these bones, in every position of the exercise.
  func least(_ rig: Rig, _ bones: Set<Int>, _ f: (V3) -> Float?) -> Float? {
    let body = v.filter { $0.tag < 22 && bones.contains($0.bone.x) }; var low: Float?
    for t in rig.ex.moments { rig.solve(t); for q in body {
      var p = V3.zero; for k in 0..<3 where q.weight[k] > 0 { p += rig.skin(q.bone[k], q.p) * q.weight[k] }
      if let x = f(p) { low = min(low ?? x, x) }
    } }
    return low
  }
  private static let trunk: Set<Int> = [Bone.pelvis, Bone.spine, Bone.chest], seatOn: Set<Int> = [Bone.pelvis, Bone.thigh(0), Bone.thigh(1)]

  /// A stack of weights on its two rods; the upper ones go up when the cable or the lever pulls.
  mutating func weights(_ rig: Rig, _ c: V3, _ along: V3, _ top: Float, _ lift: @escaping (Rig) -> Float) {
    let r = Rot.match(right, up, along, up), pitch: Float = 0.062, low = floorY + 0.11, most = max(0.05, top - low - 9 * pitch - 0.12)
    func slab(_ m: inout Mesh, _ y: Float, _ bone: Int) { m.box(V3(bone == Bone.world ? c.x : 0, y, bone == Bone.world ? c.z : 0), V3(0.125, 0.0265, 0.075), Stuff.stack, round: 0.006, turn: r, bone: bone) }
    for i in 0..<5 { slab(&self, low + (Float(i) + 0.5) * pitch, Bone.world) }
    part(rig, { (.none, V3(c.x, min(most, max(0, lift($0))), c.z)) }) { m, b in for i in 5..<9 { slab(&m, low + (Float(i) + 0.5) * pitch, b) }; m.box(V3(0, low + 9 * pitch + 0.02, 0), V3(0.05, 0.02, 0.03), Stuff.arm, round: 0.006, turn: r, bone: b) }
    for q: Float in [-0.07, 0.07] { tube([V3(c.x, floorY + 0.05, c.z) + along * q, V3(c.x, top, c.z) + along * q], 0.009, Stuff.steel) }
    link(rig, 0.006, Stuff.steel, { V3(c.x, low + 9 * pitch + min(most, max(0, lift($0))), c.z) }, { _ in V3(c.x, top, c.z) })
  }
  /// The frame round a stack: an upright at `c`, another behind it as seen along `o`, joined above and below.
  mutating func tower(_ rig: Rig, _ c: V3, _ o: V3, _ top: Float, _ lift: @escaping (Rig) -> Float) {
    let far = c + o * 0.40, eye = axes(rig.ex.pictures)[0], across = simd_cross(up, o).unit
    for p in [c, far] { beam(V3(p.x, floorY + 0.03, p.z), V3(p.x, top, p.z), 0.029); sill(p, across, 0.22) }
    beam(V3(c.x, top, c.z) - o * 0.029, V3(far.x, top, far.z) + o * 0.029, 0.029); beam(V3(c.x, floorY + 0.03, c.z), V3(far.x, floorY + 0.03, far.z), 0.029)
    weights(rig, c + o * 0.20, abs(simd_dot(o, eye)) > 0.5 ? o : across, top, lift)
  }

  // ---- what one sits or lies on ----
  /// Returns where the upright behind the back rest is, if a machine has one there.
  @discardableResult
  mutating func seating(_ rig: Rig, _ lift: @escaping (Rig) -> Float) -> Float? {
    let ex = rig.ex, flip: Float = ex.body == .faceDown ? -1 : 1, from = v.count, machine = ex.item == .machine, cable = ex.item == .cable
    func turn(_ p: V3) -> V3 { V3(p.x * flip, p.y, p.z * flip) }
    rig.solve(0); let hips = turn(rig.hips); var column: Float?
    defer { if flip < 0 { for i in from..<v.count { v[i].p = turn(v[i].p); v[i].n = turn(v[i].n) } } }
    let angle = ex.bench
    // Flat, or with the head end down.
    if let a = angle, a < 4 {
      let half = ex.extras.contains(.legsOnly) || ex.extras.contains(.chestOnly), r = Rot.lean(min(0, a)), o = V3(0, hips.y, hips.z), low = half ? -0.108 : (least(rig, Self.trunk) { p in let q = r.transpose * (turn(p) - o); return abs(q.x) < 0.14 && q.z < 0.1 ? q.y : nil } ?? -0.11) + 0.014
      let curl = ex.body == .faceDown && ex.extras.contains(.preacher), long: Float = curl ? 0.43 : half ? 0.56 : 0.62, mid = o + r * V3(0, low, ex.extras.contains(.legsOnly) ? long - 0.05 : ex.extras.contains(.chestOnly) ? -long + 0.03 : curl ? -0.10 : -long + 0.16)
      cushion(mid, 0.15, long, r)
      let under = r * V3(0, -0.098, 0); beam(mid + under + r * V3(0, 0, long * 0.86), mid + under - r * V3(0, 0, long * 0.86), 0.026)
      for z: Float in [0.70, -0.70] { let p = mid + under + r * V3(0, 0, long * z); if p.y > floorY + 0.10 { beam(p, V3(0, floorY + 0.03, p.z + (z > 0 ? 0.05 : -0.05)), 0.027) }; sill(V3(0, 0, p.z + (z > 0 ? 0.05 : -0.05))) }
      if a < -3 { let k = { rig.solve(0); return turn((rig.at[Bone.foot(0)] + rig.at[Bone.foot(1)]) / 2) }(), s = turn((rig.at[Bone.shin(0)] + rig.at[Bone.shin(1)]) / 2), q = k + V3(0, 0.03, -0.10); roller(q, 0.27); roller(s + V3(0, -0.10, -0.03), 0.27); let e = mid + under + r * V3(0, 0, long * 0.86); beam(e, V3(0, q.y - 0.02, q.z), 0.024); beam(V3(0, s.y - 0.11, s.z - 0.03), mix(e, V3(0, q.y, q.z), 0.4), 0.02) }
      return nil
    }
    let reach: ClosedRange<Float> = (hips.z - 0.10)...(hips.z + 0.20)
    let top = min(hips.y - 0.06, max(floorY + 0.25, (least(rig, Self.seatOn) { p in let q = turn(p); return abs(q.x) < 0.24 && reach.contains(q.z) ? q.y : nil } ?? hips.y - 0.12) + 0.014)), deck = top - 0.10
    guard let a = angle else {
      // No back rest: a short bench, or the seat of a machine.
      cushion(V3(0, top, hips.z + 0.05), 0.17, 0.23)
      if machine || cable { beam(V3(0, deck + 0.02, hips.z + 0.04), V3(0, floorY + 0.03, hips.z + 0.04), 0.032); beam(V3(0, deck + 0.01, hips.z - 0.10), V3(0, deck + 0.01, hips.z + 0.20), 0.024); sill(V3(0, 0, hips.z + 0.04), right, 0.20) }
      else { for z: Float in [-0.11, 0.20] { beam(V3(0, deck + 0.02, hips.z + z), V3(0, floorY + 0.03, hips.z + z * 1.25), 0.026); sill(V3(0, 0, hips.z + z * 1.25), right, 0.21) }; beam(V3(0, deck + 0.01, hips.z - 0.14), V3(0, deck + 0.01, hips.z + 0.23), 0.024) }
      return nil
    }
    let r = Rot.lean(a - 90), o = V3(0, hips.y, hips.z), depth = (least(rig, Self.trunk) { p in let q = r.transpose * (turn(p) - o); return abs(q.x) < 0.13 && q.y > 0.02 && q.y < 0.60 ? q.z : nil } ?? -0.12) + 0.014
    let long: Float = 0.40, back = o + r * V3(0, long - 0.02, depth), n = r * forward, behind = back - n * 0.085
    cushion(back, 0.15, long, r * .lean(90)); cushion(V3(0, top, hips.z + 0.07), 0.17, 0.19)
    let front = hips.z + 0.16, joint = V3(0, deck, hips.z - 0.11)
    beam(V3(0, deck + 0.005, hips.z + 0.22), joint, 0.026)
    if machine, a >= 50 {
      // The machine's own upright carries the back rest, and its weights are behind it.
      let head = behind + r * V3(0, long * 0.7, 0), foot = behind - r * V3(0, long * 0.7, 0), z = min(head.z, foot.z) - 0.075; column = z
      for p in [head, foot] { beam(V3(0, p.y, p.z), V3(0, p.y, z), 0.022) }
      beam(V3(0, deck, hips.z), V3(0, floorY + 0.03, hips.z + 0.02), 0.032); beam(V3(0, floorY + 0.03, z), V3(0, floorY + 0.03, front), 0.029); sill(V3(0, 0, front), right, 0.24)
      tower(rig, V3(0, 0, z), -forward, floorY + 1.62, lift)
      return column
    }
    // An adjustable bench: hinge under the seat, a strut behind the back rest.
    let hold = behind + r * V3(0, long * 0.25, 0), rear = min(hold.z - 0.10, hips.z - 0.42)
    beam(behind + r * V3(0, long * 0.8, 0), behind - r * V3(0, long * 0.95, 0), 0.022)
    beam(V3(0, deck, hips.z + 0.06), V3(0, floorY + 0.03, front), 0.027); beam(joint, V3(0, floorY + 0.03, hips.z + 0.02), 0.024)
    beam(hold, V3(0, floorY + 0.04, rear), 0.023); beam(V3(0, floorY + 0.03, rear), V3(0, floorY + 0.03, front), 0.027); hinge(joint, 0.042, 0.075)
    sill(V3(0, 0, rear)); sill(V3(0, 0, front))
    return nil
  }
  /// A bench across, for one part of the body only.
  mutating func benchAcross(_ at: V3, _ half: Float) {
    cushion(at, half, 0.15)
    for x: Float in [-0.62, 0.62] { let p = V3(at.x + half * x, 0, at.z); beam(V3(p.x, at.y - 0.08, p.z), V3(p.x, floorY + 0.03, p.z), 0.027); sill(p, forward, 0.20) }
    beam(V3(at.x - half * 0.8, at.y - 0.10, at.z), V3(at.x + half * 0.8, at.y - 0.10, at.z), 0.024)
  }

  // ---- cables and bands ----
  mutating func pull(_ rig: Rig, _ hips: V3, _ hands: V3) {
    let ex = rig.ex, cable = ex.item == .cable, thick: Float = cable ? 0.0065 : 0.0125, tag = cable ? Stuff.steel : Stuff.band, used = (0..<2).filter { ex.hands($0) }, d = ex.distance, y = floorY + ex.height
    func hand(_ s: Int) -> (Rig) -> V3 { { $0.at[Bone.held(s)] } }
    // What is being pulled.
    func track0(_ q: (Rig) -> V3) -> V3 { rig.solve(0); return q(rig) }
    var ends: [(Int, (Rig) -> V3)] = [], single = ex.hands != .both
    let bar: (Rig) -> V3 = { $0.at[Bone.bar] }
    switch ex.handle {
    case .single: ends = used.map { ($0, hand($0)) }
    case .bar, .ez, .lat, .close, .rope: ends = single ? [(used[0], hand(used[0]))] : [(-1, bar)]
    case .ankle: ends = used.map { s in (s, { $0.at[Bone.foot(s)] + V3(0, 0.03, 0) }) }
    case .waist where !cable: let p = V3(0, y, hips.z + (ex.from == .behind ? -1 : 1) * (d + 0.25)), o: Float = ex.from == .behind ? -0.045 : 0.045; hipBand(rig, p, behind: ex.from == .behind); beam(V3(0, floorY + 0.03, p.z + o), V3(0, max(y + 0.1, floorY + 1.2), p.z + o), 0.03); sill(V3(0, 0, p.z + o), right, 0.24); sill(V3(0, 0, p.z + o), forward, 0.24); return
    case .waist: ends = [(-1, { $0.hips + $0.turn[Bone.pelvis] * V3(0, 0.08, ex.from == .behind ? -0.13 : 0.13) })]; single = true
    case .knees: loopBand(rig, true); return
    case .ankles: loopBand(rig, false); return
    case .foot:
      // Round the front of the foot.
      for s in used { part(rig, { ($0.turn[Bone.foot(s)] * Rot.lean(90), $0.at[Bone.foot(s)]) }) { m, b in m.arc(0.072, 0.052, 0, 360, 0.022, 0.006, tag, b, mid: V3(0, 0.105, 0.042), n: 24) } }
      if ex.body == .hanging { for s in used { for x: Float in [-1, 1] { strap(rig, 0.016, 0.005, tag, { V3(0.03 * x, $0.barY - 0.02, 0.02) }, { $0.at[Bone.foot(s)] + $0.turn[Bone.foot(s)] * V3(0.07 * x, -0.03, 0.10) }, { _ in forward }) } }; box(V3(0, rig.barY, 0), V3(0.05, 0.028, 0.028), tag, round: 0.02); return }
      ends = used.map { s in (s, { $0.at[Bone.foot(s)] + $0.turn[Bone.foot(s)] * V3(0, 0.0, 0.105) }) }
    case .across:
      // Flat over the shoulder blades, round the sides and into the hands.
      let c0 = rig.rest[Bone.chest], y1: Float = 0.17, skin = v.filter { $0.tag < 22 && [Bone.chest, Bone.clavicle(0), Bone.clavicle(1), Bone.upperArm(0), Bone.upperArm(1)].contains($0.bone.x) && abs($0.p.y - c0.y - y1) < 0.03 }.map { $0.p - c0 }
      func deep(_ x: Float) -> Float { (skin.filter { abs(abs($0.x) - x) < 0.025 }.map(\.z).min() ?? -0.12) - 0.006 }
      let xs: [Float] = [-0.20, -0.15, -0.10, -0.05, 0, 0.05, 0.10, 0.15, 0.20], p = xs.map { V3($0, y1, deep(abs($0))) }
      for i in 0..<p.count - 1 { let a = p[i], b = p[i + 1]; box(c0 + (a + b) / 2, V3(simd_distance(a, b) / 2 + 0.004, 0.032, 0.005), tag, round: 0.002, turn: .match(right, up, b - a, up), bone: Bone.chest) }
      for s in 0..<2 { let q = s == 0 ? p.last! : p[0]; strap(rig, 0.024, 0.005, tag, { $0.at[Bone.chest] + $0.turn[Bone.chest] * q }, { $0.at[Bone.hand(s)] }, { $0.turn[Bone.chest] * up }) }; return
    case .none: ends = used.map { s in (s, { $0.at[Bone.hand(s)] }) }
    }
    /// How far in front of the hands the cable ends: the straps of a handle, the ring of a rope.
    let gap: Float = switch ex.handle { case .single: 0.115; case .close: 0.12; case .rope: 0.10; default: 0 }
    var tips: [(Int, (Rig) -> V3)] = []
    if ex.from == .bench {
      // Under the bench and up on both sides.
      let z = track0({ ($0.at[Bone.upperArm(0)] + $0.at[Bone.upperArm(1)]) / 2 }), top = floorY + ex.on.height
      for (s, e) in ends { let m: Float = s == 1 ? -1 : 1, edge = V3(0.175 * m, top - 0.03, z.z + 0.02), under = V3(0.165 * m, top - 0.105, z.z + 0.02); let tip: (Rig) -> V3 = { r in let h = e(r); return h + (edge - h).unit * gap }; tips.append((s, tip)); link(rig, thick, tag, { _ in edge }, tip); tube([edge, under, V3(0, under.y, under.z)], thick, tag) }
    }
    else if ex.from == .feet { for (s, e) in ends { for q in s < 0 ? [0, 1] : [s] { link(rig, thick, tag, e, { $0.at[Bone.foot(q)] + $0.turn[Bone.foot(q)] * V3(0, -0.075, 0.06) }) } } }
    else {
      var towers: [(p: V3, e: (Rig) -> V3)] = []
      func track(_ q: (Rig) -> V3) -> [V3] { ex.moments.map { rig.solve($0); return q(rig) } }
      for (s, e) in ends {
        let m: Float = (s == 1 ? -1 : 1) * (ex.crossed ? -1 : 1); var p: V3
        switch ex.from {
        case .front: p = V3(s < 0 || single ? 0 : 0.1 * m, y, max(hips.z, min(hands.z, hips.z + 0.9)) + d)
        case .behind: p = V3(s < 0 || single ? 0 : 0.1 * m, y, min(hips.z, hands.z) - d)
        case .left: p = V3(hips.x + d + 0.15, y, hips.z)
        case .right: p = V3(hips.x - d - 0.15, y, hips.z)
        case .sides: p = V3((d + 0.42) * m, y, hips.z - 0.05)
        case .frontLeft: p = V3(d * 0.75, y, hips.z + d * 0.75)
        case .frontRight: p = V3(-d * 0.75, y, hips.z + d * 0.75)
        case .above: let l = track(e); p = V3(s < 0 || single ? hands.x : rig.shoulderHalf * m, max(l.map(\.y).max()! + 0.34, floorY + (ex.body == .standing ? 2.3 : 1.9)), (l[0].z + l.last!.z) / 2)
        default: p = .zero
        }
        // The cable never runs through the feet of someone who sits in front of a low pulley.
        if ex.on == .rowSeat, ex.from == .front { p.z = max(p.z, 1.12) }
        let tip: (Rig) -> V3 = { r in let h = e(r); return h + (p - h).unit * gap }; tips.append((s, tip))
        link(rig, thick, tag, { _ in p }, tip); if !towers.contains(where: { simd_distance($0.p, p) < 0.05 }) { towers.append((p, e)) }
      }
      let near = towers.count == 2 && simd_distance(towers[0].p, towers[1].p) < 0.5, mid = towers.reduce(V3.zero) { $0 + $1.p } / Float(max(1, towers.count))
      for (p0, e) in near ? [(mid, towers[0].e)] : towers {
        let p = p0, l0 = track(e).map { simd_distance($0, p) }.min()!, e1 = near ? towers[1].e : e, l1 = track(e1).map { simd_distance($0, p) }.min()!, lift: (Rig) -> Float = { max(simd_distance(e($0), p) - l0, simd_distance(e1($0), p) - l1) }
        if ex.from == .above {
          // The station stands on the side the camera isn't on: in front of the lifter when we see the back.
          let yaw = abs(ex.pictures.yaw), front = yaw >= 90 && yaw <= 180, o = front ? forward : -forward, legs = track { ($0.at[Bone.shin(0)] + $0.at[Bone.shin(1)]) / 2 }.map { $0.z }.max()!
          let z = front ? max(legs + 0.14, p.z + 0.25) : min(hips.z - 0.34, p.z - 0.25), c = V3(p.x * (near ? 1 : 0), 0, z); if !near, p.x != towers[0].p.x { continue }
          if cable { tower(rig, c, o, p.y + 0.10, lift) } else { beam(V3(c.x, floorY + 0.03, z), V3(c.x, p.y + 0.10, z), 0.03); sill(c, right, 0.3); sill(c, forward, 0.24) }; let xs = towers.map { $0.p.x }
          for x in xs { beam(V3(x, p.y + 0.10, z), V3(x, p.y + 0.10, p.z - o.z * 0.05), 0.026); wheel(V3(x, p.y + 0.02, p.z), right, 0.05) }
          if xs.count > 1 { beam(V3(xs.min()!, p.y + 0.10, z), V3(xs.max()!, p.y + 0.10, z), 0.026) }
          if ex.body == .seated, [.bench, .seat].contains(ex.on) {
            // The rollers that keep the thighs down.
            rig.solve(0); let k = (rig.at[Bone.shin(0)] + rig.at[Bone.shin(1)]) / 2, h = rig.hips, at = mix(h, k, 0.72), over = (least(rig, [Bone.thigh(0), Bone.thigh(1)]) { abs($0.z - at.z) < 0.05 ? -$0.y : nil } ?? -at.y - 0.09) * -1
            roller(V3(0, over + 0.050, at.z), 0.24); beam(V3(0, over + 0.02, at.z), V3(0, floorY + 0.03, at.z), 0.022); beam(V3(0, floorY + 0.03, min(z, h.z)), V3(0, floorY + 0.03, max(z, at.z)), 0.029)
          }
          continue
        }
        let o = V3(p.x - hips.x, 0, p.z - hips.z).unit, side = simd_cross(up, o).unit
        if cable {
          let c = V3(p.x, 0, p.z) + o * 0.075, top = max(p.y + 0.12, floorY + 1.62)
          tower(rig, c, o, top, lift); box(V3(c.x, p.y, c.z), V3(0.042, 0.06, 0.042), Stuff.arm, round: 0.01, turn: .match(forward, up, o, up)); if near { beam(V3(c.x, p.y, c.z) - side * 0.13, V3(c.x, p.y, c.z) + side * 0.13, 0.024, Stuff.arm); for q in towers { wheel(q.p + o * 0.012, side, 0.048) } } else { wheel(p + o * 0.012, side, 0.048) }
          if ex.on == .rowSeat { beam(V3(0, floorY + 0.03, c.z), V3(0, floorY + 0.03, 0.85), 0.029) }
        } else {
          let c = V3(p.x, 0, p.z) + o * 0.045; beam(V3(c.x, floorY + 0.03, c.z), V3(c.x, max(p.y + 0.1, floorY + 1.2), c.z), 0.03); sill(c, side, 0.24); sill(c, o, 0.24); hinge(p, 0.03, 0.03, side)
        }
      }
    }
    // What the hands hold on to.
    let grip: (inout Mesh, Int) -> Void = { m, b in m.tube([V3(-0.068, 0, 0), V3(0.068, 0, 0)], 0.0175, Stuff.rubber, b); for x: Float in [-0.072, 0.072] { m.ball(V3(x, 0, 0), 0.0185, Stuff.arm, b) } }
    func straps(_ s: Int, _ tip: @escaping (Rig) -> V3) { for x: Float in [-0.072, 0.072] { link(rig, 0.0085, ex.item == .band ? Stuff.band : Stuff.arm, tip, { $0.at[Bone.held(s)] + $0.turn[Bone.held(s)] * V3(x, 0, 0) }) } }
    switch ex.handle {
    case .single: for s in used { part(rig, { ($0.turn[Bone.held(s)], $0.at[Bone.held(s)]) }, grip); if let t = tips.first(where: { $0.0 == s }) { straps(s, t.1) } }
    case .bar, .lat, .ez: let h: Float = single ? 0.12 : max(ex.handle == .lat ? 0.62 : 0.32, rig.shoulderHalf * ex.grip + 0.08); let b = single ? Bone.held(used[0]) : Bone.bar
      if ex.handle == .lat { tube([V3(-h, -0.06, 0), V3(-h + 0.16, 0, 0), V3(h - 0.16, 0, 0), V3(h, -0.06, 0)], 0.0165, Stuff.arm, b) } else if ex.handle == .ez { tube([V3(-h, 0, 0), V3(-0.18, 0, 0.03), V3(-0.09, 0, -0.01), V3(0.09, 0, -0.01), V3(0.18, 0, 0.03), V3(h, 0, 0)], 0.0165, Stuff.arm, b) } else { turned([(-h, 0), (-h, 0.0175), (h, 0.0175), (h, 0)], Stuff.arm, b) }
      ball(.zero, 0.028, Stuff.arm, b)
    case .close: for s in used { part(rig, { ($0.turn[Bone.held(s)], $0.at[Bone.held(s)]) }, grip); if let t = tips.first { straps(s, t.1) } }
    case .rope: for s in used { if let t = tips.first { link(rig, 0.015, Stuff.band, t.1, { $0.at[Bone.held(s)] + $0.turn[Bone.held(s)] * V3(0.07, 0, 0) }) } else { link(rig, 0.015, Stuff.band, single ? hand(s) : bar, hand(s)) }; part(rig, { ($0.turn[Bone.held(s)], $0.at[Bone.held(s)]) }) { m, b in m.tube([V3(-0.09, 0, 0), V3(0.07, 0, 0)], 0.017, Stuff.band, b); m.ball(V3(-0.09, 0, 0), 0.030, Stuff.rubber, b) } }
      if let t = tips.first { part(rig, { (.none, t.1($0)) }) { m, b in m.ball(.zero, 0.022, Stuff.arm, b) } }
    case .ankle: for s in used { part(rig, { ($0.turn[Bone.shin(s)], $0.at[Bone.foot(s)] + ($0.at[Bone.shin(s)] - $0.at[Bone.foot(s)]).unit * 0.05) }) { m, b in let n = m.v.count; m.turned([(-0.03, 0.045), (-0.03, 0.060), (0.03, 0.060), (0.03, 0.045)], tag == Stuff.band ? tag : Stuff.rubber, b); for i in n..<m.v.count { let q = m.v[i].p, k = m.v[i].n; m.v[i].p = V3(q.y, q.x, q.z); m.v[i].n = V3(k.y, k.x, k.z) } } }
    default: break
    }
  }
  /// A pulley: dark rim, light hub.
  mutating func wheel(_ at: V3, _ axis: V3, _ r: Float) {
    let n = v.count, m = Rot.match(right, up, axis, up); disc(r, 0.03, Stuff.rubber, Bone.world, hole: 0.0); turned([(-0.019, 0), (-0.019, r * 0.45), (0.019, r * 0.45), (0.019, 0)], Stuff.arm, Bone.world)
    for i in n..<v.count { v[i].p = at + m * v[i].p; v[i].n = m * v[i].n; v[i].rest = v[i].p }
  }

  // ---- machines ----
  /// How far the weights of a machine go up: with what the body moves.
  func machineLift(_ rig: Rig) -> (Rig) -> Float {
    let ex = rig.ex, s = ex.hands == .right ? 1 : 0
    let e: (Rig) -> V3 = switch ex.moves { case .hands: { $0.at[Bone.held(s)] }; case .upperArms: { $0.at[Bone.forearm(s)] }; case .chest: { $0.at[Bone.neck] }; case .kneesOut, .kneesIn: { $0.at[Bone.shin(0)] }; default: { ($0.at[Bone.foot(0)] + $0.at[Bone.foot(1)]) / 2 } }
    rig.solve(0); let a = e(rig); return { simd_distance(e($0), a) * 0.55 }
  }
  /// What it moves, the arm or the rails that go along, all on the frame the seat stands on. `column` is the upright behind the back rest.
  mutating func machine(_ rig: Rig, _ hips: V3, _ column: Float?) {
    let ex = rig.ex, a = Stuff.arm, used = (0..<2).filter { ex.hands($0) }, lift = machineLift(rig)
    func track(_ q: (Rig) -> V3) -> [V3] { ex.moments.map { rig.solve($0); return q(rig) } }
    func side(_ s: Int) -> Float { s == 0 ? 1 : -1 }
    func disks(_ rig: Rig, _ x: Float, _ at: @escaping (Rig) -> V3, _ r: Float = 0.17) { for m: Float in [-1, 1] { part(rig, { (.none, at($0) + V3(x * m, 0, 0)) }) { q, b in let n = q.v.count; q.disc(r, 0.05, Stuff.plate, b, hole: 0.0); q.turned([(-0.05, 0), (-0.05, 0.022), (0.05, 0.022), (0.05, 0)], Stuff.steel, b); _ = n } } }
    switch ex.moves {
    case .none: break
    case .hands:
      let paths = used.map { s in track { $0.at[Bone.held(s)] } }, p0 = paths[0], d = p0.last! - p0[0]
      let how: From = ex.pivot ?? (abs(d.x) > max(abs(d.y), abs(d.z)) * 0.9 ? .above : abs(d.y) * (ex.bench == nil ? 1 : 0.6) > abs(d.z) ? .behind : .feet)
      let wide = max(0.35, paths.flatMap { $0 }.map { abs($0.x) }.max()! + 0.03), zs = paths[0].map(\.z), ys = paths[0].map(\.y)
      for s in used { part(rig, { ($0.turn[Bone.held(s)], $0.at[Bone.held(s)]) }) { m, b in m.tube([V3(-0.085, 0, 0), V3(0.078, 0, 0)], 0.018, Stuff.rubber, b) } }
      // Someone who is not in front of an upright has the weights in front.
      var post = column
      let ahead = abs(ex.pictures.yaw) >= 90 || ex.extras.contains(.chestPad) || ex.extras.contains(.preacher)
      if column == nil, ex.body == .seated, let g = ex.bench { let z = hips.z - 0.80 * cos(rad(g)) - 0.24; post = z; tower(rig, V3(0, 0, z), -forward, floorY + 1.5, lift); beam(V3(0, floorY + 0.03, hips.z), V3(0, floorY + 0.03, z), 0.029) }
      else if column == nil, ex.body == .seated, !ahead { let z = hips.z - 0.36; post = z; tower(rig, V3(0, 0, z), -forward, floorY + 1.62, lift); beam(V3(0, floorY + 0.03, hips.z), V3(0, floorY + 0.03, z), 0.029) }
      else if column == nil, ex.body == .seated {
        // In front of the knees and, when the hands reach far forward, in front of them too.
        var z: Float = hips.z + 0.42
        if ex.extras.contains(.chestPad) { z = max(z, chestPad(rig).z + 0.12) }
        for s in 0..<2 {
          for p in track({ $0.at[Bone.shin(s)] }) { z = max(z, p.z + 0.10) }
          if ex.moves == .hands { for p in track({ $0.at[Bone.hand(s)] }) { z = max(z, p.z + 0.16) } }
        }
        post = z; tower(rig, V3(0, 0, z), forward, floorY + 1.45, lift); beam(V3(0, floorY + 0.03, hips.z), V3(0, floorY + 0.03, z), 0.029) }
      else if column == nil, ex.body == .faceDown { let z = track { $0.at[Bone.head] }.map { $0.z }.max()! + 0.42; tower(rig, V3(0, 0, z), forward, floorY + 1.3, lift); beam(V3(0, floorY + 0.03, hips.z), V3(0, floorY + 0.03, z), 0.029) }
      else if column == nil { let z = hips.z - 0.55; post = z; tower(rig, V3(0, 0, z), -forward, floorY + 1.62, lift) }
      for s in used {
        let m = side(s), h: (Rig) -> V3 = { $0.at[Bone.held(s)] }, outer: (Rig) -> V3 = { r in let q = r.turn[Bone.held(s)] * right, c = r.at[Bone.held(s)]; return c + q * ((q.x * m > 0.3 || abs(q.x) <= 0.3 && q.y < 0) ? 0.078 : -0.085) }
        if ex.extras.contains(.preacher), ex.pivot == nil {
          // A curl turns where the elbow does.
          rig.solve(0); let q = rig.at[Bone.forearm(s)], p = V3(wide * m, q.y, q.z), low = V3(p.x, floorY + 0.03, hips.z + 0.16), end: (Rig) -> V3 = { V3(wide * m, h($0).y, h($0).z) }
          link(rig, 0.022, a, { _ in p }, end); link(rig, 0.018, a, end, outer); hinge(p, 0.045, 0.05); beam(p, low, 0.022)
          if s == used[0] { beam(V3(used.count == 2 ? -low.x : 0, low.y, low.z), low, 0.026) }
          continue
        }
        switch how {
        case .above, .sides:
          // An arm that swings about an upright axis above the head, and hangs down to the hand.
          rig.solve(0); let topY = max(rig.at[Bone.head].y + 0.36, ys.max()! + 0.36), z = hips.z - 0.10, p = V3(0.15 * m, topY, z)
          link(rig, 0.026, a, { _ in p }, { V3(h($0).x, topY, h($0).z) }); link(rig, 0.022, a, { V3(h($0).x, topY + 0.02, h($0).z) }, { h($0) + V3(0, -0.10, 0) }); hinge(p, 0.045, 0.09, up)
          if s == used[0], let c = post { beam(V3(0, topY, c), V3(0, topY, z), 0.029); beam(V3(-0.15, topY, z), V3(0.15, topY, z), 0.026); beam(V3(0, floorY + 1.5, c), V3(0, topY + 0.025, c), 0.029) }
        case .behind:
          let z = post ?? hips.z - 0.4, p = V3(wide * m, (ys.min()! + ys.max()!) / 2 - 0.12, z), end: (Rig) -> V3 = { V3(wide * m, h($0).y, h($0).z) }
          link(rig, 0.024, a, { _ in p }, end); link(rig, 0.018, a, end, outer); hinge(p, 0.05, 0.06); if s == used[0] { beam(V3(used.count == 2 ? -wide * m : 0, p.y, z), p, 0.026); if p.y > floorY + 1.6 { beam(V3(0, floorY + 1.5, z), V3(0, p.y, z), 0.029) } }
        case .front:
          let z = max(zs.max()! + 0.12, post ?? 0), p = V3(wide * m, (ys.min()! + ys.max()!) / 2 + 0.25, z), end: (Rig) -> V3 = { V3(wide * m, h($0).y, h($0).z) }
          link(rig, 0.024, a, { _ in p }, end); link(rig, 0.018, a, end, outer); hinge(p, 0.05, 0.06); beam(p, V3(p.x, floorY + 0.03, z), 0.026); if s == used[0] { beam(V3(-p.x, p.y, z), p, 0.026); beam(V3(0, floorY + 0.03, hips.z), V3(0, floorY + 0.03, z), 0.029); sill(V3(0, 0, z), right, wide + 0.03) }
        default:
          // From below: the hinge is under the middle of the way, so the hand goes nearly level.
          let z = zs.min()! * 0.5 + zs.max()! * 0.5, y = min(floorY + 0.34, ys.min()! - 0.2), p = V3(wide * m, y, z), end: (Rig) -> V3 = { V3(wide * m, h($0).y, h($0).z) }
          link(rig, 0.024, a, { _ in p }, end); link(rig, 0.018, a, end, outer); hinge(p, 0.05, 0.06)
          if s == used[0] { beam(V3(used.count == 2 ? -p.x : 0, y, z), p, 0.026); beam(V3(0, y, z), V3(0, floorY + 0.03, z), 0.026); beam(V3(0, floorY + 0.03, min(hips.z, z)), V3(0, floorY + 0.03, max(hips.z + 0.16, z)), 0.029); if z > hips.z + 0.3 { sill(V3(0, 0, z), right, 0.24) } }
        }
      }
    case .feet:
      // A sled on rails: the plate keeps its angle, the weights hang on its sides.
      let on = (0..<2).filter { s in let l = ex.positions.map { $0.legs[s] }; return l[0].hips != l.last!.hips || l[0].knees != l.last!.knees || l[0].toes != l.last!.toes }, s = on.isEmpty ? 0 : on[0], split = on.count == 2 && ex.positions.contains { $0.legs[0].hips != $0.legs[1].hips }, both = on.count != 1 && !split
      for s in split ? [0, 1] : [s] {
      let sole: (Rig) -> (Rot, V3) = { r in let q = r.turn[Bone.foot(s)] * Rot.about(up, ex.positions[0].legs[s].hips == nil ? -ex.toesOut * (s == 0 ? 1 : -1) : 0); let c = r.at[Bone.foot(s)] + q * V3(0, -0.105, 0.05); return (q, both ? V3((r.at[Bone.foot(0)].x + r.at[Bone.foot(1)].x) / 2, c.y, c.z) : c) }
      rig.solve(ex.last / 2); let flat = sole(rig).0, toes = ex.positions.contains { $0.legs[s].toes != nil }
      // On the toes only, the plate stays as it is while the foot turns.
      let ball: (Rig) -> V3 = { r in r.at[Bone.foot(s)] + r.turn[Bone.foot(s)] * V3(0, -0.075, 0.14) + flat * V3(0, -0.03, 0.02) }; rig.solve(0); let ball0 = ball(rig), press = flat * -up
      let plate: (Rig) -> V3 = toes ? ex.body == .standing ? ball : { r in ball0 + press * simd_dot(ball(r) - ball0, press) } : { sole($0).1 }
      if ex.body == .standing, !ex.positions.allSatisfy({ $0.legs[s].hips == nil }) {
        // A pendulum hinged next to the hip, with its weights in front.
        part(rig, { let q = sole($0); return (q.0, q.1) }) { m, b in m.box(V3(0, -0.012, 0), V3(0.11, 0.016, 0.17), Stuff.plate, bone: b) }
        rig.solve(0); let x = rig.hips.x + side(s) * 0.34, p = V3(x, rig.hips.y - 0.02, rig.hips.z), z = max(track { $0.at[Bone.head] }.map { $0.z }.max()!, track { $0.at[Bone.hand(0)] }.map { $0.z }.max()!) + 0.16, end: (Rig) -> V3 = { V3(x, plate($0).y, plate($0).z) }
        link(rig, 0.024, a, { _ in p }, end); link(rig, 0.02, a, end, plate); hinge(p, 0.055, 0.06); tower(rig, V3(0, 0, z), forward, floorY + 1.5, lift); beam(p, V3(x, p.y, z), 0.026); beam(V3(x, p.y, z), V3(0, p.y, z), 0.026)
        break
      }
      let w = track(plate), way = w.last! - w[0], face = flat * -up, n = simd_length(way) > 0.12 ? way.unit : face; var under = V3(0, -n.z, n.y); if under.y > 0 { under = -under }; if abs(under.y) < 0.1 { under = -up.off(n).unit }
      let drop: Float = 0.23, span: Float = both ? 0.30 : 0.18, x0 = both ? 0 : w[0].x
      part(rig, { (flat, V3(x0, plate($0).y, plate($0).z)) }) { m, b in m.box(V3(0, -0.012, 0), V3(span, 0.016, 0.21), Stuff.plate, bone: b) }
      let ride: (Rig) -> V3 = { V3(x0, plate($0).y, plate($0).z) + under * drop + face * 0.06 }; link(rig, 0.024, a, { V3(x0, plate($0).y, plate($0).z) + face * 0.03 - under * 0.10 }, { ride($0) + face * 0.10 }); link(rig, 0.024, a, { V3(x0, plate($0).y, plate($0).z) + face * 0.03 + under * 0.12 }, ride)
      part(rig, { (.none, ride($0) + face * 0.10) }) { m, b in m.tube([V3(-span - 0.05, 0, 0), V3(span + 0.05, 0, 0)], 0.02, Stuff.steel, b) }
      if column == nil { disks(rig, span + 0.06, { ride($0) + face * 0.10 }, 0.15) }
      let p0 = V3(x0, w[0].y, w[0].z) + under * drop + face * 0.06, p1 = V3(x0, w.last!.y, w.last!.z) + under * drop + face * 0.06, from = p0 - n * 0.28, to = p1 + n * 0.36
      for q: Float in [-1, 1] { let x = V3((span - 0.05) * q, 0, 0); beam(from + x, to + x, 0.022); for e in [from, to] where e.y > floorY + 0.12 { beam(e + x, V3(e.x + x.x, floorY + 0.03, e.z), 0.022) } }
      let far = max(from.z, to.z), near = min(from.z, to.z); if near < 3 { beam(V3(0, floorY + 0.03, min(near, hips.z)), V3(0, floorY + 0.03, max(far, hips.z)), 0.029) }; sill(V3(0, 0, abs(far - hips.z) > abs(near - hips.z) ? far : near), right, 0.32)
      }
    case .shins, .heels:
      let on = (0..<2).filter { s in ex.positions[0].legs[s].knees != ex.positions.last!.legs[s].knees || ex.positions[0].legs[s].hips != ex.positions.last!.legs[s].hips }, s = on.first ?? 0, both = on.count != 1, sign: Float = ex.moves == .shins ? 1 : -1
      let e: (Rig) -> V3 = { r in let k = r.at[Bone.shin(s)], f = r.at[Bone.foot(s)], c = f + (k - f).unit * 0.11 + r.turn[Bone.shin(s)] * V3(0, 0, 0.108 * sign); return both ? V3((r.at[Bone.foot(0)].x + r.at[Bone.foot(1)].x) / 2, c.y, c.z) : c }
      part(rig, { (.none, e($0)) }) { m, b in m.roller(.zero, both ? 0.27 : 0.12, b) }
      rig.solve(0); let k = rig.at[Bone.shin(s)], x: Float = both ? 0.315 : k.x + side(s) * 0.17
      let lie = ex.body == .faceDown, base = V3(0, lie ? hips.y - 0.20 : hips.y - 0.21, lie ? hips.z - 0.10 : hips.z + 0.16)
      for q: Float in both ? [-1, 1] : [1] { let p = V3(x * q, k.y, k.z); link(rig, 0.022, a, { _ in p }, { V3(x * q, e($0).y, e($0).z) }); link(rig, 0.016, a, { V3(x * q, e($0).y, e($0).z) }, e); beam(p, V3(p.x, base.y, mix(base.z, k.z, 0.45)), 0.023); beam(V3(p.x, base.y, mix(base.z, k.z, 0.45)), V3(p.x * 0.4, base.y, base.z), 0.023); hinge(p, 0.055, 0.06) }
      if ex.body == .standing { let z = max(k.z + 0.30, track { $0.at[Bone.head] }.map { $0.z }.max()! + 0.16); tower(rig, V3(0, 0, z), forward, floorY + 1.3, lift); beam(V3(x, k.y, k.z), V3(x, floorY + 0.03, k.z), 0.026); beam(V3(x, floorY + 0.03, k.z), V3(x, floorY + 0.03, z), 0.026) }
      else if column == nil { let z = lie ? max(track { $0.at[Bone.hand(0)] }.map { $0.z }.max()!, hips.z + 0.9) + 0.16 : hips.z - 0.55, o = lie ? forward : -forward; tower(rig, V3(0, 0, z), o, floorY + (lie ? 1.05 : 1.5), lift); beam(V3(0, floorY + 0.03, hips.z), V3(0, floorY + 0.03, z), 0.029) }
    case .kneesOut, .kneesIn:
      let sign: Float = ex.moves == .kneesOut ? 1 : -1
      for s in 0..<2 { let m = side(s), e: (Rig) -> V3 = { r in let k = r.at[Bone.shin(s)], t = (k - r.at[Bone.thigh(s)]).unit; return k - t * 0.10 + simd_cross(up, t).unit * (0.115 * m * sign) }, p = V3(0.10 * m, hips.y - 0.22, hips.z + 0.06)
        part(rig, { r in let t = (r.at[Bone.shin(s)] - r.at[Bone.thigh(s)]).unit; return (.match(forward, up, t, up), e(r)) }) { mesh, b in mesh.box(.zero, V3(0.028, 0.075, 0.12), Stuff.pad, round: 0.024, bone: b) }
        link(rig, 0.022, a, { _ in p }, { V3(e($0).x, p.y, e($0).z) + V3(0.03 * m * sign, 0, 0) }); link(rig, 0.02, a, { V3(e($0).x, p.y, e($0).z) + V3(0.03 * m * sign, 0, 0) }, { e($0) + V3(0.03 * m * sign, 0, 0) }); hinge(p, 0.045, 0.06, up)
        // Something to put the feet on.
        rig.solve(0); let f = rig.at[Bone.foot(s)]; if f.y > floorY + 0.14 { box(V3(f.x, f.y - 0.09, f.z + 0.05), V3(0.07, 0.012, 0.13), Stuff.rubber) } }
      if column == nil { let z = hips.z - 0.5; tower(rig, V3(0, 0, z), -forward, floorY + 1.5, lift); beam(V3(0, floorY + 0.03, hips.z), V3(0, floorY + 0.03, z), 0.029) }
    case .shoulders:
      // Pads on the shoulders. Standing, they and the back pad are a sled on two rails.
      if ex.body == .standing {
        rig.solve(0); let r0 = rig.turn[Bone.chest], h0 = rig.hips, g: Float = ex.extras.contains(.chestPad) ? 1 : -1, n = r0 * up
        let depth = (least(rig, Self.trunk) { _ in nil } ?? 0) + { () -> Float in rig.solve(0); let body = v.filter { $0.tag < 22 && Self.trunk.contains($0.bone.x) }; return body.map { q in var p = V3.zero; for k in 0..<3 where q.weight[k] > 0 { p += rig.skin(q.bone[k], q.p) * q.weight[k] }; return (r0.transpose * (p - h0)).z * -g }.min()! * -g }() - 0.012 * g
        let sled: (Rig) -> V3 = { V3(0, $0.hips.y, $0.hips.z) }
        part(rig, { (r0, sled($0)) }) { m, b in m.cushion(V3(0, g > 0 ? 0.42 : 0.30, depth), 0.16, g > 0 ? 0.24 : 0.36, .lean(-90 * g), b); m.box(V3(0, 0.32, depth + 0.10 * g), V3(0.24, 0.05, 0.025), a, bone: b) }
        for s in 0..<2 { let m = side(s), top: (Rig) -> V3 = { r in V3(0, 0, 0) + r.at[Bone.clavicle(s)] * 0.25 + r.at[Bone.upperArm(s)] * 0.75 + r0 * V3(0, 0.092, 0.01) }
          part(rig, { (r0, top($0)) }) { q, b in q.box(.zero, V3(0.05, 0.026, 0.062), Stuff.pad, round: 0.024, bone: b); q.box(V3(0.0, 0.034, 0.05 * g), V3(0.022, 0.010, 0.11), a, round: 0.006, bone: b) }
          link(rig, 0.017, a, { top($0) + r0 * V3(0, 0.034, 0.15 * g) }, { sled($0) + r0 * V3(0.16 * m, 0.62, depth + 0.09 * g) }) }
        let q = track(sled), l = q.map { simd_dot($0 - q[0], n) }, base = q[0] + r0 * V3(0, 0, depth + 0.15 * g), lo = base + n * ((floorY + 0.04 - base.y) / n.y), hi = base + n * (max(0, l.max()!) + 0.82)
        for x: Float in [-0.20, 0.20] { beam(lo + V3(x, 0, 0), hi + V3(x, 0, 0), 0.022); if abs(hi.z - lo.z) > 0.2 { beam(hi + V3(x, 0, 0), V3(x, floorY + 0.03, hi.z), 0.022) } }
        beam(hi - V3(0.2, 0, 0), hi + V3(0.2, 0, 0), 0.022); sill(V3(0, 0, hi.z), right, 0.28)
        disks(rig, 0.29, { let c = sled($0) + r0 * V3(0, 0.12, depth + 0.15 * g); return base + n * simd_dot(c - base, n) }, 0.17)
        part(rig, { let c = sled($0) + r0 * V3(0, 0.12, depth + 0.15 * g); return (.none, base + n * simd_dot(c - base, n)) }) { m, b in m.tube([V3(-0.32, 0, 0), V3(0.32, 0, 0)], 0.02, Stuff.steel, b) }
        let f = track { ($0.at[Bone.foot(0)] + $0.at[Bone.foot(1)]) / 2 }[0]; beam(V3(0, floorY + 0.03, min(hi.z, lo.z)), V3(0, floorY + 0.03, max(lo.z, f.z + 0.02)), 0.028); if f.z > lo.z + 0.1 { box(V3(0, floorY - 0.012, f.z + 0.02), V3(0.34, 0.014, 0.24), Stuff.plate) }
      } else {
        for s in 0..<2 { part(rig, { ($0.turn[Bone.chest], $0.at[Bone.clavicle(s)] * 0.4 + $0.at[Bone.upperArm(s)] * 0.6) }) { m, b in m.box(V3(0, 0.115, 0), V3(0.055, 0.035, 0.10), Stuff.pad, round: 0.03, bone: b) } }
      }
    case .chest:
      let ahead = (ex.pivot ?? .behind) == .front || ex.positions.last!.lean + ex.positions.last!.round > ex.positions[0].lean + ex.positions[0].round, rc0 = rig.rest[Bone.chest], skin = v.filter { $0.tag < 22 && $0.bone.x == Bone.chest && abs($0.p.y - rc0.y - 0.12) < 0.06 && abs($0.p.x) < 0.14 }.map { $0.p.z - rc0.z }, z: Float = ahead ? min(0.215, (skin.max() ?? 0.18) + 0.028) : max(-0.215, (skin.min() ?? -0.18) - 0.028)
      part(rig, { ($0.turn[Bone.chest], $0.at[Bone.chest]) }) { m, b in m.box(V3(0, 0.12, z), V3(0.17, 0.075, 0.036), Stuff.pad, round: 0.032, bone: b) }
      let p = V3(0.27, hips.y + 0.02, hips.z)
      for s in 0..<2 { let m = side(s), o = V3(p.x * m, p.y, p.z), e: (Rig) -> V3 = { $0.at[Bone.chest] + $0.turn[Bone.chest] * V3(0.27 * m, 0.12, z + (ahead ? 0.03 : -0.03)) }; link(rig, 0.022, a, { _ in o }, e); link(rig, 0.018, a, e, { $0.at[Bone.chest] + $0.turn[Bone.chest] * V3(0.10 * m, 0.12, z + (ahead ? 0.03 : -0.03)) }); hinge(o, 0.06, 0.05); beam(o, V3(o.x, hips.y - 0.21, hips.z), 0.023); beam(V3(o.x, hips.y - 0.21, hips.z), V3(0, hips.y - 0.21, hips.z), 0.023) }
      if column == nil { let zc = hips.z - 0.52; tower(rig, V3(0, 0, zc), -forward, floorY + 1.5, lift); beam(V3(0, floorY + 0.03, hips.z), V3(0, floorY + 0.03, zc), 0.029) }
    case .upperArms:
      rig.solve(0)
      for s in used { let m = side(s), e: (Rig) -> V3 = { r in let u = r.at[Bone.upperArm(s)], b = r.at[Bone.forearm(s)], d = (b - u).unit; return b - d * 0.05 + (r.turn[Bone.chest] * V3(m, 0, 0)).off(d) * 0.07 }
        part(rig, { r in (.match(up, right, r.at[Bone.upperArm(s)] - r.at[Bone.forearm(s)], right), e(r)) }) { mesh, b in mesh.box(.zero, V3(0.03, 0.09, 0.055), Stuff.pad, round: 0.026, bone: b) }
        rig.solve(0); let z = column ?? hips.z - 0.45, u = rig.at[Bone.upperArm(s)], p = V3(u.x, u.y + 0.02, z); link(rig, 0.022, a, { _ in p }, { e($0) + V3(0.035 * m, 0, 0) }); hinge(p, 0.05, 0.07); beam(p, V3(0, p.y, z), 0.025) }
      if column == nil { tower(rig, V3(0, 0, hips.z - 0.45), -forward, floorY + 1.62, lift) }
    case .knees, .thighs:
      let under = ex.body == .dips || ex.body == .hanging, k: (Rig) -> V3 = { r in let c = (r.at[Bone.shin(0)] + r.at[Bone.shin(1)]) / 2; return under ? c + V3(0, -0.075, -0.12) : c + (r.hips - c) * (ex.moves == .knees ? 0.14 : 0.4) + V3(0, 0.075, 0) }
      let e = track(k)
      if under {
        // The pad one kneels on goes up and down in front of the weights.
        let z = e[0].z - 0.42, ys = e.map(\.y), top = max(rig.barY + 0.03, floorY + 1.6)
        part(rig, { (.none, k($0)) }) { m, b in m.cushion(.zero, 0.22, 0.17, .none, b) }
        link(rig, 0.024, a, { V3(0, k($0).y - 0.09, k($0).z) }, { V3(0, k($0).y - 0.09, z) }); part(rig, { V3(0, k($0).y - 0.09, z).asPlace }) { m, b in m.box(.zero, V3(0.042, 0.07, 0.042), a, round: 0.01, bone: b) }
        tower(rig, V3(0, 0, z), -forward, top, { ys.max()! - k($0).y }); beam(V3(0, floorY + 0.03, z), V3(0, floorY + 0.03, 0.14), 0.029)
      } else {
        // The pad on the knees hangs on an arm hinged in front, with a weight on it.
        part(rig, { (.none, k($0)) }) { m, b in m.box(V3(0, 0.030, 0), V3(0.25, 0.034, 0.075), Stuff.pad, round: 0.03, bone: b) }
        let toe = track { $0.at[Bone.foot(0)] }.map { $0.z }.max()! + 0.36, p = V3(0, floorY + 0.40, max(toe, e[0].z + 0.45)), top: (Rig) -> V3 = { k($0) + V3(0, 0.085, 0) }
        link(rig, 0.024, a, { _ in p }, top); hinge(p, 0.05, 0.07); beam(p, V3(0, floorY + 0.03, p.z), 0.028); beam(V3(0, floorY + 0.03, hips.z), V3(0, floorY + 0.03, p.z), 0.029); sill(V3(0, 0, p.z), right, 0.24)
        let hang: (Rig) -> V3 = { mix(p, top($0), 0.52) + V3(0, 0.03, 0) }; disks(rig, 0.075, hang, 0.15)
      }
    case .hips:
      part(rig, { ($0.turn[Bone.pelvis], $0.hips) }) { m, b in m.roller(V3(0, 0.05, 0.19), 0.22, b) }; let p = V3(0, floorY + 0.32, hips.z + 0.85); link(rig, 0.024, a, { _ in p }, { $0.hips + $0.turn[Bone.pelvis] * V3(0, 0.05, 0.19) }); hinge(p, 0.05, 0.07); beam(p, V3(0, floorY + 0.03, p.z), 0.028); beam(V3(0, floorY + 0.03, hips.z), V3(0, floorY + 0.03, p.z), 0.029); sill(V3(0, 0, p.z)); disks(rig, 0.075, { mix(p, $0.hips, 0.5) }, 0.15)
    }
  }
  /// Where the pad in front of the chest is.
  func chestPad(_ rig: Rig) -> V3 {
    rig.solve(0); let r = rig.turn[Bone.chest], c = rig.at[Bone.chest], body = v.filter { $0.tag < 22 && Self.trunk.contains($0.bone.x) }
    let z = body.compactMap { q -> Float? in var p = V3.zero; for k in 0..<3 where q.weight[k] > 0 { p += rig.skin(q.bone[k], q.p) * q.weight[k] }; let l = r.transpose * (p - c); return abs(l.x) < 0.12 && l.y > -0.10 && l.y < 0.24 ? l.z : nil }.max() ?? 0.15
    return c + r * V3(0, 0.06, z - 0.012)
  }
}
extension V3 { var asPlace: (Rot, V3) { (.none, self) } }
