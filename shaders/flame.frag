#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// The streak fire (flames/shader_flame.dart), in two looks. Three tongues grow from one bed and melt into each other as a distance field;
// noise that flows upwards bends them and tears their tips off. Realistic: fine noise, and the heat inside picks the color. Stylized: big
// soft noise, and the field is cut into four flat tones. Time only ever grows, so nothing repeats.
uniform vec2 uSize;
uniform float uTime;    // seconds
uniform float uIgnite;  // 0 out, 1 burning
uniform float uFlare;   // 0 calm, 1 the moment the number ticks
uniform float uDetail;  // how fine the noise is (small flames need big shapes)
uniform float uFlat;    // 1: stylized
uniform float uPixel;   // one physical pixel, in heights
uniform vec3 uDeep;
uniform vec3 uMid;
uniform vec3 uHot;
uniform vec3 uCore;

out vec4 fragColor;

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
  return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

float fbm(vec2 p) {
  float v = 0.0, a = 0.5;
  for (int i = 0; i < 4; i++) {
    v += a * noise(p);
    p = mat2(1.6, 1.2, -1.2, 1.6) * p + 7.3;
    a *= 0.5;
  }
  return v / 0.9375;
}

float smax(float a, float b, float k) {
  float h = clamp(0.5 + 0.5 * (a - b) / k, 0.0, 1.0);
  return mix(b, a, h) + k * h * (1.0 - h);
}

// How far inside one tongue p is (negative outside): round below, a long taper to a tip that leans by [lean].
float tongue(vec2 p, float x0, float tall, float wide, float lean) {
  float u = p.y / tall;
  if (u <= 0.0) return -length(vec2(p.x - x0, p.y));
  if (u >= 1.0) return -length(p - vec2(x0 + lean, tall));
  float c = x0 + lean * u * u;
  float w = wide * 2.12 * sqrt(u) * pow(max(1.0 - u, 0.0), 0.72);
  return w - abs(p.x - c);
}

float beat(float rate, float seed) { return noise(vec2(uTime * rate, seed)) - 0.5; }

// The whole fire; s scales it towards the bed (the inner tones are smaller fires of the same shape).
float fire(vec2 p, float tall, float wide, float s) {
  float h = tall * s, w = wide * mix(1.0, s, 0.92);
  // The side tongues stand a little higher, so the bed is round. The inner tones are calmer: one tongue leads.
  float k = 0.075 * mix(0.55, 1.0, s);
  float calm = mix(0.72, 1.0, smoothstep(0.3, 0.8, s));
  vec2 r = p - vec2(0.0, 0.030 * h);
  float d = tongue(p, 0.0, h * (0.98 + 0.10 * beat(0.9, 3.0)), w * 0.80, 0.16 * beat(0.6, 7.0));
  d = smax(d, tongue(r, -w * 0.34, h * calm * (0.62 + 0.34 * beat(0.8, 21.0)), w * 0.60, -w * (0.62 + 0.7 * beat(0.7, 33.0))), k);
  d = smax(d, tongue(r, w * 0.36, h * calm * (0.68 + 0.34 * beat(0.75, 45.0)), w * 0.58, w * (0.60 + 0.7 * beat(0.65, 57.0))), k);
  // A clean round bed under all of them.
  float bowl = (p.y - 1.15 * p.x * p.x / max(s, 0.2)) * 0.9 - 0.014;
  return -smax(-d, -bowl, 0.02);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  vec2 p = vec2((uv.x - 0.5) * uSize.x / uSize.y, (1.0 - uv.y - 0.08) / 0.92);
  float t = uTime;
  float tall = uIgnite * (0.76 + 0.16 * uFlare);
  float wide = 0.235 * (0.7 + 0.3 * uIgnite) * (1.0 + 0.08 * uFlare);
  float up = clamp(p.y / max(tall, 0.001), 0.0, 1.3);
  float loose = smoothstep(0.04, 0.85, up);

  vec3 c;
  float a;
  if (uFlat > 0.5) {
    // One slow swell, one smaller: big, soft S-curves that travel up.
    float n1 = noise(vec2(p.x * 1.3 + 3.0, p.y * 2.5 - t * 1.05));
    float n2 = noise(vec2(p.x * 2.6 + 9.0, p.y * 4.6 - t * 1.7));
    vec2 q = p + vec2(((n1 - 0.5) * 0.30 + (n2 - 0.5) * 0.10) * loose * uIgnite, 0.0);
    float pinch = (noise(vec2(p.x * 3.4 + 40.0, p.y * 4.2 - t * 1.45)) - 0.62) * 0.20 * smoothstep(0.42, 1.0, up);
    float aa = max(uPixel, 0.0005);
    float d0 = fire(q, tall, wide, 1.0) + min(pinch, 0.0) * 1.2;
    float d1 = fire(q - vec2(0.0, 0.016), tall, wide, 0.78) + min(pinch, 0.0);
    float d2 = fire(q - vec2(0.0, 0.030), tall, wide, 0.55);
    float d3 = fire(q - vec2(0.0, 0.042), tall, wide, 0.32);
    a = smoothstep(-aa, aa, d0);
    c = mix(uDeep, uMid, smoothstep(-aa, aa, d1));
    c = mix(c, uHot, smoothstep(-aa, aa, d2));
    c = mix(c, uCore, smoothstep(-aa, aa, d3));
  } else {
    vec2 k = vec2(p.x * 3.2, p.y * 2.3 - t * 1.3) * uDetail;
    float n1 = fbm(k);
    float n2 = fbm(k * 1.9 + vec2(4.1 + n1 * 1.8, -t * 1.0));
    float n3 = fbm(k * 3.7 + vec2(n2 * 2.2, -t * 1.6));
    vec2 q = p + vec2(((n1 - 0.5) * 0.42 + (n2 - 0.5) * 0.16) * loose, (n2 - 0.5) * 0.10 * loose);
    wide *= 0.88;
    float d = fire(q, tall * 1.08, wide, 1.0);
    // Torn by the air, more and more towards the top.
    d += ((n2 - 0.54) * 0.20 + (n3 - 0.5) * 0.12) * loose;
    float edge = mix(0.045, 0.075, loose);
    a = smoothstep(0.0, edge, d) * smoothstep(0.0, 0.11, up);
    float heat = d / (wide * 0.80) * (1.18 - 0.52 * up) + (n2 - 0.5) * 0.75 + (n3 - 0.5) * 0.45 + 0.18 * uFlare;
    heat -= (1.0 - smoothstep(0.0, 0.14, up)) * 0.22; // coolest right at the bed
    c = mix(uDeep, uMid, smoothstep(0.04, 0.40, heat));
    c = mix(c, uHot, smoothstep(0.38, 0.78, heat));
    c = mix(c, uCore, smoothstep(0.74, 1.18, heat));
    // Thin flame lets the dark through.
    a *= mix(1.0, 0.72 + 0.28 * smoothstep(0.0, 0.3, heat), loose);
  }

  // The air around it glows.
  vec2 g = vec2(p.x * 1.2, p.y - tall * 0.38);
  float halo = exp(-dot(g, g) * 12.0) * uIgnite * (0.24 + 0.26 * uFlare) * (0.9 + 0.2 * noise(vec2(t * 3.1, 9.0)));
  halo *= smoothstep(0.0, 0.14, min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y)));

  fragColor = vec4(c * a + uMid * halo * (1.0 - a), a + halo * 0.45 * (1.0 - a)) * clamp(uIgnite * 4.0, 0.0, 1.0);
}
