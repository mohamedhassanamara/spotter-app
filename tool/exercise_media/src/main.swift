import CoreGraphics
import Foundation
import simd

let fast = flag("--fast")

/// The images of an exercise: its positions as flat drawings, moving and side by side, and one picture of the 3D figure with its muscles in colour.
func images(_ job: Job, _ out: URL) throws {
  let ex = job.ex, poses = job.poses, r = try Renderer(job.mesh), work = FileManager.default.temporaryDirectory.appendingPathComponent("exercise_\(UUID().uuidString)")
  try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true); defer { try? FileManager.default.removeItem(at: work) }
  func file(_ n: String) -> URL { work.appendingPathComponent(n) }
  let small = Float(ex.thumbnail)

  // ---- the muscles ----
  try save(image(try r.draw(poses[small]!, job.filmed(900, 540, rays: fast ? 16 : 144))), file("muscles.png"))
  try webp("cwebp", ["-quiet", "-q", "78", file("muscles.png").path, "-o", out.appendingPathComponent("muscles.webp").path])

  // ---- the drawings ----
  let flat = axes(ex.pictures); var s = Scene(); s.flat = 1; s.ortho = 1; s.spp = fast ? 9 : 36; s.toWorld = world(flat)
  func bounds(_ ps: [(p: V3, n: V3)]) -> (lo: V3, hi: V3) { var lo = V3(repeating: 9), hi = -lo; for p in ps { let q = flat.transpose * p.p; lo = min(lo, q); hi = max(hi, q) }; return (lo, hi) }
  /// One position, `scale` pixels to a unit, with the point `at` of it in the middle.
  func picture(_ t: Float, _ w: Int, _ h: Int, _ scale: Float, _ at: V3) throws -> CGImage {
    var c = s; c.size = SIMD2(Float(w), Float(h)); c.half = c.size / 2 / scale; c.eye = flat * V3(at.x, at.y, 20); return image(try r.draw(poses[t]!, c))
  }
  let moments = ex.moments, boxes = moments.map { bounds(poses[$0]!) }, lo = boxes.map(\.lo).reduce(V3(repeating: 9)) { min($0, $1) }, hi = boxes.map(\.hi).reduce(V3(repeating: -9)) { max($0, $1) }

  /// The hand large, with its arm, the bar or dumbbell in it and the pad under it, in a round frame. Nothing else: no plates, no other arm.
  func closeUp(_ t: Float, _ px: Int) throws -> CGImage {
    let (h, view) = ex.closeUp!, near = axes(view), v = job.mesh.v, hand = v.indices.filter { v[$0].tag < 22 && v[$0].bone.x == Bone.hand(h) }
    let wrists = moments.map { t in hand.reduce(V3.zero) { $0 + poses[t]![$1].p } / Float(hand.count) }, mean = wrists.reduce(V3.zero, +) / Float(wrists.count)
    // A hand that only bends moves in the frame; one that travels is followed.
    let travels = wrists.map { simd_distance($0, mean) }.max()! > 0.12, mid = near.transpose * (travels ? hand.reduce(V3.zero) { $0 + poses[t]![$1].p } / Float(hand.count) : mean)
    let arm: Set<Int> = h == 0 ? [5, 6, 7, 8] : [12, 13, 14, 15], dumbbell = [.dumbbells, .dumbbell].contains(ex.item)
    var pose = poses[t]!, sum = V3.zero, count: Float = 0
    for i in v.indices where v[i].tag < 22 && v[i].bone.x == (h == 0 ? 6 : 13) { sum += pose[i].p; count += 1 }
    // What is left out shrinks to a point inside the upper arm, out of the frame.
    let gone = sum / count
    for i in v.indices where v[i].tag < 22 ? !arm.contains(v[i].bone.x) : v[i].tag == Stuff.plate && !dumbbell || v[i].tag != Stuff.plate && v[i].bone.x == Bone.world && v[i].tag != Stuff.pad || v[i].bone.x == Bone.hand(1 - h) { pose[i].p = gone }
    let away = near.transpose * gone, lean: Float = away.x > mid.x ? 0.03 : -0.03
    var c = s; c.toWorld = world(near); c.size = SIMD2(Float(px), Float(px)); c.half = SIMD2(repeating: 0.19); c.eye = near * V3(mid.x + lean, mid.y, mid.z + 8)
    let g = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let line = CGFloat(px) * 0.022, round = CGRect(x: 0, y: 0, width: px, height: px).insetBy(dx: line / 2 + 1, dy: line / 2 + 1)
    g.saveGState(); g.addEllipse(in: round); g.clip(); g.setFillColor(red: 0.21, green: 0.26, blue: 0.36, alpha: 1); g.fill([round]); g.draw(image(try r.draw(pose, c)), in: CGRect(x: 0, y: 0, width: px, height: px)); g.restoreGState()
    g.setStrokeColor(red: 0.75, green: 0.78, blue: 0.81, alpha: 1); g.setLineWidth(line); g.strokeEllipse(in: round)
    return g.makeImage()!
  }

  // Moving: every position from the same spot, there and back.
  let side: Float = 600, n = moments.count; var k = side * 0.95 / max(hi.x - lo.x, hi.y - lo.y), at = (lo + hi) / 2, corner: (x: Float, y: Float)?
  let disc: Float = 236
  if ex.closeUp != nil {
    // The person stands at the bottom, as large as leaves a corner at the top free for the hand.
    let all = moments.flatMap { t in poses[t]!.map { p -> SIMD2<Float> in let q = flat.transpose * p.p; return SIMD2(q.x, q.y) } }
    while corner == nil {
      at.y = lo.y + (side / 2 - side * 0.025) / k
      let free = [disc / 2 + 6, side - disc / 2 - 6].map { x -> (x: Float, y: Float, hits: Int) in
        let c = SIMD2(x, side - disc / 2 - 6); return (c.x, c.y, all.reduce(0) { $0 + (simd_distance(($1 - SIMD2(at.x, at.y)) * k + side / 2, c) < disc / 2 + 8 ? 1 : 0) })
      }.min { $0.hits < $1.hits }!
      if free.hits == 0 { corner = (free.x, free.y) } else { k *= 0.97 }
    }
  }
  for (i, t) in moments.enumerated() {
    var p = try picture(t, Int(side), Int(side), k, at)
    if let c = corner {
      let g = CGContext(data: nil, width: Int(side), height: Int(side), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
      g.draw(p, in: CGRect(x: 0, y: 0, width: Int(side), height: Int(side))); g.draw(try closeUp(t, Int(disc)), in: CGRect(x: CGFloat(c.x - disc / 2), y: CGFloat(c.y - disc / 2), width: CGFloat(disc), height: CGFloat(disc))); p = g.makeImage()!
    }
    try save(p, file("\(i).png"))
  }
  let order = ex.around ? Array(0..<n) : Array(0..<n) + (1..<n - 1).reversed()
  try webp("img2webp", ["-loop", "0", "-lossy", "-q", "70", "-m", "4"] + order.flatMap { i in ["-d", ex.around ? "450" : i == 0 || i == n - 1 ? "800" : n == 3 ? "260" : "420", file("\(i).png").path] } + ["-o", out.appendingPathComponent("steps.webp").path])

  // Side by side, on rows of four at most.
  let W = 900, per = n > 4 ? (n + 1) / 2 : n, rows = (n + per - 1) / per, H = n > 3 ? 420 : 460, m: Float = 24, gap: Float = 30, tall = hi.y - lo.y
  let wide = (0..<rows).map { q in boxes[(q * per)..<min(n, (q + 1) * per)].reduce(Float(0)) { $0 + $1.hi.x - $1.lo.x } }.max()!, scale = min((Float(W) - 2 * m - gap * Float(per - 1)) / wide, (Float(H) - 2 * m) / tall)
  let high = Int(tall * scale + 2 * m), ctx = CGContext(data: nil, width: W, height: high * rows, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  for q in 0..<rows {
    let row = Array((q * per)..<min(n, (q + 1) * per)), used = row.reduce(Float(0)) { $0 + (boxes[$1].hi.x - boxes[$1].lo.x) * scale }, free = (Float(W) - used) / Float(row.count + 1); var x = free
    for i in row { let b = boxes[i], w = Int(((b.hi.x - b.lo.x) * scale).rounded(.up)) + 4; ctx.draw(try picture(moments[i], w, high, scale, V3((b.lo.x + b.hi.x) / 2, (lo.y + hi.y) / 2, 0)), in: CGRect(x: Int(x), y: (rows - 1 - q) * high, width: w, height: high)); x += Float(w) + free }
  }
  try save(ctx.makeImage()!, file("positions.png")); try webp("cwebp", ["-quiet", "-q", "70", "-alpha_q", "80", file("positions.png").path, "-o", out.appendingPathComponent("positions.webp").path])

  // For lists: fits in a circle.
  let q = bounds(poses[small]!), c = (q.lo + q.hi) / 2, e = poses[small]!.reduce(Float(0.1)) { let d = flat.transpose * $1.p - c; return max($0, hypot(d.x, d.y)) }
  try save(ex.smallCloseUp ? try closeUp(small, 200) : try picture(small, 200, 200, 200 * 0.48 / e, c), file("small.png")); try webp("cwebp", ["-quiet", "-q", "80", file("small.png").path, "-o", out.appendingPathComponent("small.webp").path])
}

run(images)
