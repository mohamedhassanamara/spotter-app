import Foundation
import Metal
import simd

struct Scene {
  var toWorld = matrix_identity_float4x4, eye = V3.zero, key = V3.zero, size = SIMD2<Float>.zero, half = SIMD2<Float>.zero, back = V3.zero
  var ortho: Float = 0, spp: Float = 64, floor: Float = floorY, span: Float = 0, main: UInt32 = 0, helping: UInt32 = 0, flat: UInt32 = 0
}
struct Pixels { let width: Int, height: Int; var data: [UInt8] }   // RGBA, not premultiplied

final class Renderer {
  private let device: MTLDevice, queue: MTLCommandQueue, pipe: MTLComputePipelineState, mesh: Mesh
  private var tris: [SIMD3<UInt32>] = [], edges: [(Int, Int)] = [], index: MTLBuffer
  private let fixed: [[Float]], near: [[Int]]

  init(_ mesh: Mesh) throws {
    guard let d = MTLCreateSystemDefaultDevice(), d.supportsRaytracing, let q = d.makeCommandQueue() else { throw Problem("this Mac's graphics chip can't trace rays (it needs an Apple chip)") }
    device = d; queue = q; self.mesh = mesh
    pipe = try d.makeComputePipelineState(function: try d.makeLibrary(source: shaderSource, options: nil).makeFunction(name: "render")!)
    // Every triangle becomes four, rounded by its normals: no corners in the outline.
    var seen: [UInt64: Int] = [:]
    func middle(_ a: UInt32, _ b: UInt32, _ edges: inout [(Int, Int)]) -> UInt32 {
      let k = UInt64(min(a, b)) << 32 | UInt64(max(a, b)); if let i = seen[k] { return UInt32(i) }
      let i = mesh.v.count + edges.count; edges.append((Int(min(a, b)), Int(max(a, b)))); seen[k] = i; return UInt32(i)
    }
    var e: [(Int, Int)] = [], t: [SIMD3<UInt32>] = []
    for f in mesh.t { let x = middle(f.x, f.y, &e), y = middle(f.y, f.z, &e), z = middle(f.z, f.x, &e); t += [SIMD3(f.x, x, z), SIMD3(x, f.y, y), SIMD3(z, y, f.z), SIMD3(x, y, z)] }
    edges = e; tris = t
    index = d.makeBuffer(bytes: t.flatMap { [$0.x, $0.y, $0.z] }, length: t.count * 12)!
    func extra(_ v: Vertex) -> [Float] {
      let bone = v.from ?? v.bone
      func w(_ ok: (Int) -> Bool) -> Float { (0..<3).reduce(0) { $0 + (bone[$1] < 19 && ok(bone[$1]) ? v.weight[$1] : 0) } }
      guard v.tag < 22 else { return [v.rest.x, v.rest.y, v.rest.z, Float(v.tag), 0, 1, 0, 0, 0] }
      return [v.rest.x, v.rest.y, v.rest.z, Float(v.tag), v.core, v.shade, w { [6, 7, 8, 13, 14, 15].contains($0) }, w { $0 == 11 || $0 == 18 }, w { $0 == 4 }]
    }
    var around = [Set<Int>](repeating: [], count: mesh.v.count)
    for f in mesh.t where mesh.v[Int(f.x)].tag < 22 { for (a, b) in [(f.x, f.y), (f.y, f.z), (f.z, f.x)] { around[Int(a)].insert(Int(b)); around[Int(b)].insert(Int(a)) } }
    // Points in the same place are one point to the light, or their seam shows.
    var same: [SIMD3<Int32>: [Int]] = [:]
    for i in mesh.v.indices where mesh.v[i].tag < 22 { let p = mesh.v[i].p * 16000; same[SIMD3(Int32(p.x), Int32(p.y), Int32(p.z) + (mesh.v[i].core < 0 ? 1_000_000 : 0)), default: []].append(i) }
    for g in same.values where g.count > 1 { let all = g.reduce(into: Set(g)) { $0.formUnion(around[$1]) }; for i in g { around[i] = all } }
    near = around.map { $0.sorted() }
    let base = mesh.v.map(extra)
    fixed = base + e.map { a, b in zip(base[a], base[b]).enumerated().map { $0.offset == 3 ? $0.element.0 : ($0.element.0 + $0.element.1) / 2 } }
  }

  func draw(_ given: [(p: V3, n: V3)], _ scene: Scene) throws -> Pixels {
    var posed = given
    // A drawing has a few big shadows, not every muscle: the flat pictures light a smoother body.
    if scene.flat == 1 {
      for _ in 0..<15 { let old = posed; for i in posed.indices where !near[i].isEmpty { posed[i].n = (near[i].reduce(old[i].n) { $0 + old[$1].n }).unit } }
      for i in posed.indices { posed[i].n = near[i].isEmpty ? given[i].n : (posed[i].n * 0.95 + given[i].n * 0.05).unit }
    }
    var all = posed; all.reserveCapacity(fixed.count)
    for (a, b) in edges {
      let A = posed[a], B = posed[b], m = (A.p + B.p) / 2, qa = m - A.n * simd_dot(m - A.p, A.n), qb = m - B.n * simd_dot(m - B.p, B.n)
      all.append((m * 0.4 + (qa + qb) * 0.3, (A.n + B.n).unit))
    }
    let verts = device.makeBuffer(length: fixed.count * 60)!, f = verts.contents().bindMemory(to: Float.self, capacity: fixed.count * 15)
    for (i, v) in all.enumerated() { let o = f + i * 15; for k in 0..<3 { o[k] = v.p[k]; o[3 + k] = v.n[k] }; for k in 0..<9 { o[6 + k] = fixed[i][k] } }

    let g = MTLAccelerationStructureTriangleGeometryDescriptor()
    g.vertexBuffer = verts; g.vertexStride = 60; g.vertexFormat = .float3; g.indexBuffer = index; g.indexType = .uint32; g.triangleCount = tris.count; g.opaque = true
    let desc = MTLPrimitiveAccelerationStructureDescriptor(); desc.geometryDescriptors = [g]
    let sizes = device.accelerationStructureSizes(descriptor: desc)
    let width = Int(scene.size.x), height = Int(scene.size.y), td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: false)
    td.usage = .shaderWrite; td.storageMode = .shared
    guard let accel = device.makeAccelerationStructure(size: sizes.accelerationStructureSize), let scratch = device.makeBuffer(length: max(sizes.buildScratchBufferSize, 16), options: .storageModePrivate),
          let tex = device.makeTexture(descriptor: td), let cb = queue.makeCommandBuffer(), let be = cb.makeAccelerationStructureCommandEncoder() else { throw Problem("the graphics chip has no memory left") }
    be.build(accelerationStructure: accel, descriptor: desc, scratchBuffer: scratch, scratchBufferOffset: 0); be.endEncoding()
    let ce = cb.makeComputeCommandEncoder()!; var s = scene
    ce.setComputePipelineState(pipe); ce.setTexture(tex, index: 0); ce.setBytes(&s, length: MemoryLayout<Scene>.stride, index: 0); ce.setAccelerationStructure(accel, bufferIndex: 1); ce.setBuffer(verts, offset: 0, index: 2); ce.setBuffer(index, offset: 0, index: 3)
    ce.dispatchThreads(MTLSize(width: width, height: height, depth: 1), threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1)); ce.endEncoding(); cb.commit(); cb.waitUntilCompleted()
    if let e = cb.error { throw Problem("drawing failed: \(e.localizedDescription)") }
    var out = [UInt8](repeating: 0, count: width * height * 4); tex.getBytes(&out, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
    return Pixels(width: width, height: height, data: out)
  }
}
