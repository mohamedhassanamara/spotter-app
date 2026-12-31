import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import simd

/// Reading the documents, checking the movement, and the light of the 3D figure.

private var args = Array(CommandLine.arguments.dropFirst())
func flag(_ f: String) -> Bool { if let i = args.firstIndex(of: f) { args.remove(at: i); return true }; return false }

func image(_ p: Pixels) -> CGImage {
  CGImage(width: p.width, height: p.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: p.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
          provider: CGDataProvider(data: Data(p.data) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
}
func save(_ i: CGImage, _ url: URL) throws {
  let d = CGImageDestinationCreateWithURL(url as CFURL, (url.pathExtension == "jpg" ? UTType.jpeg : UTType.png).identifier as CFString, 1, nil)!
  CGImageDestinationAddImage(d, i, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
  if !CGImageDestinationFinalize(d) { throw Problem("could not write \(url.path)") }
}

/// Which way the camera looks: x to the right of the picture, y up, z towards the camera.
func axes(_ v: View) -> Rot { Rot.about(up, v.yaw) * Rot.about(right, -v.pitch) }
func world(_ r: Rot) -> simd_float4x4 { simd_float4x4(SIMD4(r[0], 0), SIMD4(r[1], 0), SIMD4(r[2], 0), SIMD4(0, 0, 0, 1)) }

/// Every file for the app is a WebP: a third of the size of a PNG. macOS reads them but can't write them, so Google's own tools do.
func webp(_ tool: String, _ words: [String]) throws {
  guard let path = ["/opt/homebrew/bin/", "/usr/local/bin/"].map({ $0 + tool }).first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else { throw Problem("\(tool) is missing. Install it with: brew install webp") }
  let p = Process(); p.executableURL = URL(fileURLWithPath: path); p.arguments = words; p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
  try p.run(); p.waitUntilExit(); if p.terminationStatus != 0 { throw Problem("\(tool) could not make \(words.last ?? "the picture")") }
}

/// How deep a weight goes into the legs or the trunk. The arms and hands may touch it.
func clash(_ mesh: Mesh, _ pose: [(p: V3, n: V3)], _ ex: Exercise) -> Float {
  if ex.barOn != .hands { return 0 }
  let arms: Set<Int> = [5, 6, 7, 8, 12, 13, 14, 15]
  let body = mesh.v.indices.filter { mesh.v[$0].tag < 22 && mesh.v[$0].bone.x < Bone.bar && !arms.contains(mesh.v[$0].bone.x) }.map { pose[$0] }
  let weights = mesh.v.indices.filter { mesh.v[$0].tag == Stuff.bell && ![.cable, .band, .machine, .straps].contains(ex.item) || mesh.v[$0].tag == Stuff.plate && mesh.v[$0].bone.x != Bone.world && ex.item != .machine }.map { pose[$0].p }
  var deep: Float = 0
  for w in weights { if let b = body.min(by: { simd_distance_squared($0.p, w) < simd_distance_squared($1.p, w) }) { deep = max(deep, -simd_dot(w - b.p, b.n)) } }
  return deep
}

/// One exercise that passed the checks, in all the positions it goes through.
struct Job {
  let ex: Exercise, rig: Rig, mesh: Mesh, poses: [Float: [(p: V3, n: V3)]], warnings: [String]
}

/// Draws a position that can't be right too, to see what is wrong with it.
private let anyway = flag("--anyway")
private func prepare(_ node: Node, _ body: (Mesh, [V3])) throws -> Job {
  let ex = try Exercise(node), rig = Rig(body.1, ex)
  var mesh = body.0; mesh.equip(rig)
  if let p = ex.partner {
    let r = Rig(body.1, try Exercise(p.does)); var m = body.0; m.equip(r); for i in m.v.indices where m.v[i].tag < 22 { m.v[i].core = -1 }
    let from = UInt32(mesh.v.count); mesh.v += m.v.map { var v = $0; v.from = v.from ?? v.bone; v.bone = SIMD3(Bone.world, 0, 0); v.weight = V3(1, 0, 0); return v }; mesh.t += m.t.map { $0 &+ SIMD3(repeating: from) }
    rig.partner = (r, m, .about(up, p.turn), p.at)
  }
  var poses: [Float: [(p: V3, n: V3)]] = [:], warnings: [String] = []
  let moments = Array(Set(ex.moments + stride(from: 0, through: ex.last, by: 0.5))).sorted()
  func name(_ t: Float) -> String { t == 0 ? "in the first position" : t == ex.last ? "in the last position" : t == t.rounded() ? "in position \(Int(t) + 1)" : "between positions \(Int(t) + 1) and \(Int(t) + 2)" }
  func wrong(_ s: String) throws { if !anyway { throw Problem(s) }; if !warnings.contains(s) { warnings.append(s) } }
  var deep: (cm: Float, t: Float) = (0, 0), low: (y: Float, t: Float) = (9, 0)
  for t in moments {
    rig.solve(t); if let w = rig.trouble, t == t.rounded() || !w.hasSuffix("lean more") { try wrong("\(name(t)): \(w)") }
    if rig.short > 0.03 { try wrong("\(name(t)): a hand or a foot can't reach by \(Int(rig.short * 90)) cm. Change \"grip width\" or the arm angles, or \"feet width\", \"foot forward\" or \"knees\"") }
    let pose = rig.pose(mesh); if ex.moments.contains(t) { poses[t] = pose }
    if pose.contains(where: { !$0.p.x.isFinite || !$0.p.y.isFinite || !$0.p.z.isFinite }) { throw Problem("\(name(t)): this position can't be worked out; check its angles") }
    for (i, q) in pose.enumerated() where mesh.v[i].bone.x != Bone.world && q.p.y < low.y { low = (q.p.y, t) }
    let c = clash(mesh, pose, ex) * 90; if c > deep.cm { deep = (c, t) }
  }
  if low.y < floorY - 0.075 { try wrong("\(name(low.t)): something goes \(Int((floorY - low.y) * 90)) cm into the floor. Raise the arms or legs, bend them more, or use a smaller weight size") }
  if deep.cm > 2.5 { warnings.append("the weight goes \(Int(deep.cm.rounded())) cm into the body \(name(deep.t)). Raise the arms a little more there, or move them to the side") }
  return Job(ex: ex, rig: rig, mesh: mesh, poses: poses, warnings: warnings)
}

extension Job {
  /// The light, the background and the camera of the 3D figure: as close as it can be with the whole movement in the picture.
  func filmed(_ width: Int, _ height: Int, rays: Float) -> Scene {
    var s = Scene(); for m in ex.main { s.main |= 1 << m }; for m in ex.helping { s.helping |= 1 << m }
    let cam = axes(ex.video), aspect = Float(width) / Float(height), tan_ = tan(rad(11)), reach = SIMD2(tan_ * aspect, tan_) * 0.90
    s.size = SIMD2(Float(width), Float(height)); s.half = SIMD2(tan_ * aspect, tan_); s.toWorld = world(cam); s.back = V3(repeating: 0.72); s.spp = rays
    var mid = V3.zero, dist: Float = 0
    let points = poses.values.flatMap { $0.map { cam.transpose * $0.p } }
    for _ in 0..<12 {
      var lo = SIMD2<Float>(9, 9), hi = -lo; dist = 0
      for p in points { let q = p - mid; dist = max(dist, abs(q.x) / reach.x + q.z, abs(q.y) / reach.y + q.z) }
      for p in points { let q = p - mid, a = SIMD2(q.x, q.y) / (dist - q.z); lo = min(lo, a); hi = max(hi, a) }
      mid.x += (lo.x + hi.x) / 2 * dist; mid.y += (lo.y + hi.y) / 2 * dist
    }
    s.eye = cam * (mid + V3(0, 0, dist)); s.key = cam * V3(-2.2, 2.6, 2.4) + V3(0, 1, 0)
    return s
  }

  /// What the app needs to know, next to the pictures.
  fileprivate func describe(_ out: URL) throws {
    let info: [String: Any] = ["id": ex.id, "name": ex.name, "other_names": ex.others, "steps": ex.steps, "positions": ex.moments.count,
                               "files": ["moving": "steps.webp", "positions": "positions.webp", "small": "small.webp", "muscles": "muscles.webp"],
                               "muscles": ["main": ex.main.sorted().map { muscleNames[$0] }, "helping": ex.helping.sorted().map { muscleNames[$0] }]]
    try JSONSerialization.data(withJSONObject: info, options: [.prettyPrinted, .sortedKeys]).write(to: out.appendingPathComponent("info.json"))
  }
}

/// All exercises that are there, on one page to look through.
private func overview(_ root: URL) throws {
  let all = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil).compactMap { d -> (String, String)? in
    guard let data = try? Data(contentsOf: d.appendingPathComponent("info.json")), let i = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let n = i["name"] as? String else { return nil }; return (n, d.lastPathComponent)
  }.sorted { $0.0.localizedStandardCompare($1.0) == .orderedAscending }
  func safe(_ s: String) -> String { s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: "\"", with: "&quot;") }
  let cards = all.map { "<figure><img loading=\"lazy\" alt=\"\" src=\"\($0.1)/steps.webp\"><figcaption>\(safe($0.0))<small>\($0.1)</small></figcaption></figure>" }.joined(separator: "\n")
  try """
  <!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Exercise images</title>
  <style>body{margin:0;padding:20px;background:#121214;color:#f2f2f3;font:15px/1.35 -apple-system,system-ui,sans-serif}h1{font-size:20px;margin:0 0 16px}main{display:grid;grid-template-columns:repeat(auto-fill,minmax(200px,1fr));gap:12px}figure{margin:0;background:#1c1c1f;border-radius:14px;padding:8px 8px 12px}img{width:100%;aspect-ratio:1;object-fit:contain;display:block}figcaption{text-align:center}small{display:block;color:#a0a0a8;font-size:12px;overflow-wrap:anywhere}</style>
  <h1>\(all.count) exercises</h1><main>\(cards)</main></html>
  """.write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
}

/// <tool> <body.bin> <out folder> <the app's library.json> [--check] [--new] [--fast] <documents.yaml> …
func run(_ make: (Job, URL) throws -> Void) -> Never {
  setvbuf(stdout, nil, _IONBF, 0)
  let checkOnly = flag("--check"), newOnly = flag("--new"); _ = anyway
  guard args.count > 3 else { print("Give me at least one exercise document."); exit(2) }
  var good = 0, failed: [String] = [], look: [String] = [], waiting = 0, skipped = 0, seen: [String: String] = [:]
  do {
    let body = try loadBody(args[0]), root = URL(fileURLWithPath: args[1])
    var known = Set<String>()
    if let d = try? Data(contentsOf: URL(fileURLWithPath: args[2])), let l = try? JSONSerialization.jsonObject(with: d) as? [String: Any] { for k in ["exercises", "customs"] { for e in l[k] as? [[String: Any]] ?? [] { if let i = e["id"] as? String { known.insert(i) } } } }
    for file in args.dropFirst(3) {
      guard let source = try? String(contentsOfFile: file, encoding: .utf8) else { print("PROBLEM: can't read \(file)"); failed.append(file); continue }
      // One file can hold many exercises, each starting with ---
      var docs: [(line: Int, text: [String])] = [(0, [])]
      for (i, l) in source.components(separatedBy: "\n").enumerated() { let t = l.hasSuffix("\r") ? String(l.dropLast()) : l; if t.hasPrefix("---") { docs.append((i + 1, [])) } else { docs[docs.count - 1].text.append(t) } }
      for d in docs where d.text.contains(where: { let t = $0.trimmingCharacters(in: .whitespaces); return !t.isEmpty && !t.hasPrefix("#") }) {
        func field(_ k: String) -> String? { d.text.first { $0.hasPrefix(k + ":") }.map { $0.dropFirst(k.count + 1).replacingOccurrences(of: #"\s#.*$"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces) } }
        if field("waiting for") != nil { waiting += 1; continue }
        let title = field("name") ?? field("id") ?? "line \(d.line + 1)", clock = Date()
        do {
          try autoreleasepool {
            let node = try Node.parse(d.text.joined(separator: "\n"), first: d.line)
            if newOnly, let i = field("id")?.components(separatedBy: " #")[0].trimmingCharacters(in: .whitespaces), FileManager.default.fileExists(atPath: root.appendingPathComponent(i + "/info.json").path) { skipped += 1; seen[i] = title; return }
            let job = try prepare(node, body), id = job.ex.id
            if let other = seen[id] { throw Problem("\"id: \(id)\" is already used by \(other)") }; seen[id] = title
            if !known.isEmpty, !known.contains(id), !job.ex.isNew { throw Problem("the app has no exercise with \"id: \(id)\". Copy the id from the app's list, or add \"new exercise: yes\"") }
            for w in job.warnings { look.append("\(title): \(w)") }
            if !checkOnly { let out = root.appendingPathComponent(id); try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true); try make(job, out); try job.describe(out) }
            good += 1; print("ok  \(title)" + (checkOnly ? "" : String(format: "  %.1f s", Date().timeIntervalSince(clock))))
          }
        } catch { failed.append("\(title) (\((file as NSString).lastPathComponent), line \(d.line + 1)): \(error)"); print("PROBLEM  \(failed.last!)") }
      }
    }
    if !checkOnly, good > 0 { try overview(root) }
    if !look.isEmpty { print("\nLOOK AT THESE (they are made, but check the picture):"); look.forEach { print("  \($0)") } }
    if !failed.isEmpty { print("\nPROBLEMS:"); failed.forEach { print("  \($0)") } }
    print("\n\(good) \(checkOnly ? "fine" : "made"), \(failed.count) with a problem" + (waiting > 0 ? ", \(waiting) still waiting" : "") + (skipped > 0 ? ", \(skipped) already there" : "") + (known.isEmpty ? "" : ". The app has \(known.count) exercises; \(known.subtracting(seen.keys).count) are not in these documents"))
  } catch { print("PROBLEM: \(error)"); exit(1) }
  exit(failed.isEmpty ? 0 : 1)
}
