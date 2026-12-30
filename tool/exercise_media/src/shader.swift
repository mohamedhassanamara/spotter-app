/// The light and the surfaces. Rays are traced by the graphics chip: real soft shadows and bounced light for the film, flat colours for the pictures.
let shaderSource = """
#include <metal_stdlib>
#include <metal_raytracing>
using namespace metal; using namespace raytracing;

struct Vert { packed_float3 p, n, rest; float tag, core, shade, arm, foot, head; };
struct Scene { float4x4 toWorld; float3 eye, key; float2 size, half_; float3 back; float ortho, spp, floor_, span; uint main_, helping, flat_; };

static uint next(thread uint &s) { s = s * 747796405u + 2891336453u; uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u; return (w >> 22u) ^ w; }
static float rnd(thread uint &s) { return float(next(s) >> 8) / 16777216.0; }
static float3 around(float3 n, float2 u) {
  float a = 6.2831853 * u.x, z = 1 - 2 * u.y, r = sqrt(max(0.0, 1 - z * z)); return normalize(n * 1.0001 + float3(r * cos(a), r * sin(a), z));
}
static float soft(float a, float b, float x) { return smoothstep(a, b, x); }

struct Look { float3 color; float shine, rough; };

// The same clothes in the film and in the pictures; where they end is worked out from the figure's own standing pose, so the edges are sharp.
static int cloth(float3 r, float arm, float foot, float head) {   // 0 skin, 1 shirt, 2 shorts, 3 shoe, 4 sock, 5 hair, 6 sole
  if (head > 0.5) { float3 c = r - float3(0, 0.875, -0.01); return c.y > mix(-0.050, 0.046 - 1.6 * r.x * r.x, smoothstep(-0.040, 0.034, c.z)) ? 5 : 0; }
  if (arm > 0.5) return 0;
  if (r.y < -0.80) return 4;
  float ax = abs(r.x);
  if (r.y < 0.150) return r.y > -0.27 ? 2 : 0;
  // A tank top: straps over the shoulders, open at the neck and the arms.
  float neck = r.z > -0.05 ? 0.585 + 1.9 * ax * ax * 6.0 : 0.655 + 8.0 * ax * ax;
  float armhole = 0.150 + 0.9 * pow(max(0.0, 0.60 - r.y), 1.35);
  if (r.y > neck || (r.y > 0.42 && ax > armhole)) return 0;
  return 1;
}

static Look look(constant Scene &s, uint tag, float3 rest, float core, float shade, float arm, float foot, float head) {
  Look l; l.shine = 0.25; l.rough = 0.45;
  if (tag >= 22) {
    if (tag == 22) { l.color = float3(0.34, 0.345, 0.36); l.shine = 0.8; l.rough = 0.22; }
    else if (tag == 23) { l.color = float3(0.045, 0.047, 0.052); l.shine = 0.35; l.rough = 0.4; }
    else if (tag == 24) { l.color = float3(0.050, 0.052, 0.060); l.shine = 0.3; l.rough = 0.5; }
    else if (tag == 25) { l.color = float3(0.40, 0.405, 0.42); l.shine = 0.5; l.rough = 0.35; }
    else if (tag == 27) { l.color = float3(0.055, 0.057, 0.064); l.shine = 0.15; }
    else if (tag == 28) { l.color = float3(0.55); l.shine = 0.1; }
    else if (tag == 29) { l.color = float3(0.16, 0.20, 0.26); l.shine = 0.1; }
    else if (tag == 30) { l.color = float3(0.13, 0.17, 0.24); l.shine = 0.3; }
    else if (tag == 31) { l.color = float3(0.22, 0.20, 0.18); l.shine = 0.1; }
    else if (tag == 32) { l.color = float3(0.45); l.shine = 0.05; }
    else if (tag == 33) { l.color = float3(0.62, 0.63, 0.65); l.shine = 0.5; l.rough = 0.35; }
    else if (tag == 34) { l.color = float3(0.09, 0.093, 0.10); l.shine = 0.3; }
    else if (tag == 35) { l.color = float3(0.03); l.shine = 0.1; }
    else { l.color = float3(0.040, 0.042, 0.047); l.shine = 0.4; l.rough = 0.35; }
    return l;
  }
  int c = cloth(rest, arm, foot, head);
  bool works = core >= 0 && tag < 20 && ((s.main_ >> tag) & 1), helps = core >= 0 && tag < 20 && ((s.helping >> tag) & 1);
  float3 body = float3(0.36, 0.362, 0.375);
  l.color = body;
  if (c == 2) { l.color = float3(0.050, 0.051, 0.057); l.shine = 0.08; l.rough = 0.8; }
  else if (c == 4) l.color = float3(0.55);
  if ((works || helps) && c != 3 && c != 4) {
    float k = soft(0.0, 0.55, core);
    float3 hot = works ? mix(float3(0.50, 0.085, 0.018), float3(0.82, 0.155, 0.018), k) : mix(float3(0.42, 0.27, 0.20), float3(0.62, 0.30, 0.15), k);
    l.color = hot; l.shine = 0.28; l.rough = 0.42;
  }
  l.color *= mix(1.0, shade, 0.8);
  return l;
}

struct Hit { float3 p, n, rest; float t, core, shade, arm, foot, head; uint tag; bool ok; };
static Hit trace(ray r, primitive_acceleration_structure as, device const Vert *v, device const packed_uint3 *ix) {
  intersector<triangle_data> it; it.assume_geometry_type(geometry_type::triangle); it.force_opacity(forced_opacity::opaque);
  auto h = it.intersect(r, as); Hit o; o.ok = h.type != intersection_type::none; if (!o.ok) return o;
  uint3 i = uint3(ix[h.primitive_id]); float2 b = h.triangle_barycentric_coord; float w = 1 - b.x - b.y;
  device const Vert &A = v[i.x], &B = v[i.y], &C = v[i.z];
  o.t = h.distance; o.p = r.origin + r.direction * h.distance; o.n = normalize(float3(A.n) * w + float3(B.n) * b.x + float3(C.n) * b.y);
  float3 g = cross(float3(B.p) - float3(A.p), float3(C.p) - float3(A.p)); if (dot(g, r.direction) > 0) g = -g; g = normalize(g);
  if (dot(o.n, r.direction) > 0) o.n = normalize(o.n - 1.02 * dot(o.n, r.direction) * r.direction);
  o.p += g * 0.0009;
  o.rest = float3(A.rest) * w + float3(B.rest) * b.x + float3(C.rest) * b.y;
  o.core = A.core * w + B.core * b.x + C.core * b.y; o.shade = A.shade * w + B.shade * b.x + C.shade * b.y;
  o.arm = A.arm * w + B.arm * b.x + C.arm * b.y; o.foot = A.foot * w + B.foot * b.x + C.foot * b.y; o.head = A.head * w + B.head * b.x + C.head * b.y; o.tag = uint(A.tag + 0.5);
  return o;
}
static bool blocked(float3 p, float3 d, float far, primitive_acceleration_structure as) {
  intersector<> it; it.assume_geometry_type(geometry_type::triangle); it.force_opacity(forced_opacity::opaque); it.accept_any_intersection(true);
  ray r(p, d, 0.0005, far); return it.intersect(r, as).type != intersection_type::none;
}
static float3 sky(float3 d) { return mix(float3(0.62, 0.62, 0.64), float3(1.02, 1.03, 1.06), soft(-0.3, 0.9, d.y)); }

kernel void render(texture2d<float, access::write> out [[texture(0)]], constant Scene &s [[buffer(0)]], primitive_acceleration_structure as [[buffer(1)]],
                   device const Vert *v [[buffer(2)]], device const packed_uint3 *ix [[buffer(3)]], uint2 px [[thread_position_in_grid]]) {
  uint seed = px.x * 1973u + px.y * 9277u + 26699u; next(seed);
  float3 X = s.toWorld[0].xyz, Y = s.toWorld[1].xyz, Z = s.toWorld[2].xyz; int n = int(s.spp), g = max(1, int(sqrt(s.spp))); float4 sum = 0;
  for (int k = 0; k < n; k++) {
    float2 j = float2((k % g + rnd(seed)) / g, (k / g + rnd(seed)) / g), uv = ((float2(px) + j) / s.size * 2 - 1) * s.half_; uv.y = -uv.y;
    ray r; if (s.ortho > 0.5) { r = ray(s.eye + X * uv.x + Y * uv.y, -Z, 0.001, 100); } else { r = ray(s.eye, normalize(X * uv.x + Y * uv.y - Z), 0.001, 100); }
    Hit h = trace(r, as, v, ix);
    if (s.flat_ == 1) {
      if (!h.ok) continue;
      float3 c; int w = h.tag < 22 ? cloth(h.rest, h.arm, h.foot, h.head) : -1;
      if (w == 0) c = float3(0.965, 0.735, 0.565); else if (w == 1) c = h.core < -0.5 ? float3(0.44, 0.51, 0.60) : float3(0.735, 0.755, 0.795); else if (w == 2) c = float3(0.300, 0.325, 0.385);
      else if (h.tag == 27) c = float3(0.300, 0.325, 0.385); else if (w == 4 || h.tag == 28) c = float3(0.86, 0.87, 0.90); else if (w == 5) c = float3(0.36, 0.245, 0.19);
      else if (h.tag == 22) c = float3(0.76, 0.78, 0.81); else if (h.tag == 23) c = float3(0.40, 0.42, 0.47); else if (h.tag == 24) c = float3(0.34, 0.50, 0.74); else if (h.tag == 25) c = float3(0.47, 0.50, 0.56);
      else if (h.tag == 29) c = float3(0.95, 0.53, 0.35); else if (h.tag == 30) c = float3(0.42, 0.60, 0.90); else if (h.tag == 31) c = float3(0.78, 0.62, 0.46); else if (h.tag == 32) c = float3(0.56, 0.58, 0.63);
      else if (h.tag == 33) c = float3(0.80, 0.82, 0.86); else if (h.tag == 34) c = float3(0.31, 0.33, 0.38); else if (h.tag == 35) c = float3(0.225, 0.24, 0.28);
      else c = float3(0.60, 0.62, 0.66);
      float d = dot(h.n, normalize(X * -0.45 + Y * 0.75 + Z * 0.62));
      float dark = 1 - soft(0.16, 0.20, d);
      // One tone darker away from the light is all the shading there is.
      c *= mix(float3(1), w == 0 || w == 5 ? float3(0.80, 0.77, 0.79) : float3(0.78, 0.785, 0.80), dark);
      sum += float4(c, 1); continue;
    }
    // The floor is only its shadow, so the background has no horizon.
    float tf = r.direction.y < -1e-4 ? (s.floor_ - r.origin.y) / r.direction.y : -1; bool onFloor = tf > 0 && (!h.ok || tf < h.t);
    if (!h.ok && !onFloor) { sum += float4(s.back, 1); continue; }
    float3 p = onFloor ? r.origin + r.direction * tf + float3(0, 0.0009, 0) : h.p, N = onFloor ? float3(0, 1, 0) : h.n;
    float2 u = float2(rnd(seed), rnd(seed)); float a = 6.2831853 * u.x, q = sqrt(u.y) * 0.95; float3 kd = normalize(s.key), kx = normalize(cross(kd, float3(0, 1, 0))), ky = cross(kx, kd);
    float3 L = s.key + kx * q * cos(a) + ky * q * sin(a) - p; float ld = length(L); L /= ld; float nl = max(0.0, dot(N, L));
    float lit = nl > 0 && !blocked(p, L, ld, as) ? 1.0 : 0.0; float3 d = around(N, float2(rnd(seed), rnd(seed)));
    if (onFloor) {
      float open = blocked(p, d, 3, as) ? 0.0 : 1.0, far = soft(1.2, 2.6, length(p.xz)); sum += float4(s.back * mix(mix(0.36, 1.0, 0.45 * lit + 0.55 * open), 1.0, far), 1); continue;
    }
    Look l = look(s, h.tag, h.rest, h.core, h.shade, h.arm, h.foot, h.head);
    float3 amb; Hit b = trace(ray(p, d, 0.0005, 6), as, v, ix);
    if (b.ok) { Look m = look(s, b.tag, b.rest, b.core, b.shade, b.arm, b.foot, b.head); amb = m.color * 0.55; } else amb = d.y < -0.05 ? s.back * 0.62 : sky(d);
    float3 V = -r.direction, H = normalize(L + V); float nh = max(0.0, dot(N, H)), al = l.rough * l.rough, dd = nh * nh * (al * al - 1) + 1, D = al * al / (3.14159 * dd * dd);
    float fr = 0.04 + 0.96 * pow(1 - max(0.0, dot(N, V)), 5.0);
    float3 R = reflect(r.direction, N); float3 mir = blocked(p, R, 4, as) ? float3(0.12) : sky(R) * (0.35 + 0.65 * soft(-0.1, 0.9, R.y));
    float3 c = l.color * (lit * nl * 0.92 + amb * 0.52) + l.shine * (min(D, 6.0) * 0.10 * lit * nl + mir * (h.tag == 22 ? 0.55 : fr * 0.8));
    sum += float4(min(c, float3(4)), 1);
  }
  if (s.flat_ == 1) { float al = sum.a / n; out.write(float4(al > 0 ? sum.rgb / sum.a : float3(0), al), px); return; }
  float3 c = sum.rgb / n;
  // The background keeps its exact colour; only what is brighter than it is rolled off.
  c = select(c, 0.8 + (1 - exp(-(c - 0.8) / 0.2)) * 0.2, c > 0.8);
  c = select(1.055 * pow(c, 1 / 2.4) - 0.055, 12.92 * c, c < 0.0031308); out.write(float4(c, 1), px);
}
"""
