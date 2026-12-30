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

  // Moving: every position from the same spot, there and back.
  let side: Float = 600, k = side * 0.95 / max(hi.x - lo.x, hi.y - lo.y), n = moments.count
  for (i, t) in moments.enumerated() { try save(try picture(t, Int(side), Int(side), k, (lo + hi) / 2), file("\(i).png")) }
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
  try save(try picture(small, 200, 200, 200 * 0.48 / e, c), file("small.png")); try webp("cwebp", ["-quiet", "-q", "80", file("small.png").path, "-o", out.appendingPathComponent("small.webp").path])
}

run(images)
