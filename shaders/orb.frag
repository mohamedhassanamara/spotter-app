#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// The Engine orb (lib/features/cardio/presentation/engine_orb.dart): a ball of moving plasma in flat tones, like the streak fire, with a
// crown of flames around it. What a tier looks like is only numbers. Time never wraps, so there is no seam.
uniform vec2 uSize;
uniform float uTime;    // seconds
uniform float uR;       // the ball's radius, pixels
uniform float uGlow;
uniform float uCrown;   // how far the flames reach out of the ball, in radii
uniform float uRise;    // 0: they reach out all around, 1: upwards
uniform float uGrain;   // how fine the plasma is
uniform float uSwirl;   // turns around a dark eye
uniform float uCracks;  // a crust with light in its cracks
uniform float uRays;    // a star's rays, in radii
uniform float uHeat;    // moves the tones towards the core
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

mat2 turn(float a) { float c = cos(a), s = sin(a); return mat2(c, s, -s, c); }

void main() {
  // y up, the ball has radius 1.
  vec2 p = (FlutterFragCoord().xy - uSize * 0.5) / uR;
  p.y = -p.y;
  float t = uTime, aa = 1.2 / uR;
  float r = length(p);
  vec2 dir = p / max(r, 0.001);

  // The crown: noise that flows away from the ball (up, when it rises) pushes the edge out.
  float up = dir.y * 0.5 + 0.5;
  vec2 flow = mix(dir * 2.6 + vec2(0.0, 0.0), p * 1.5, uRise);
  float n1 = noise(flow * 1.25 + vec2(7.0, -t * mix(0.0, 1.5, uRise)) + (1.0 - uRise) * vec2(t * 0.55, t * 0.35));
  float n2 = noise(flow * 2.7 + vec2(21.0, -t * mix(0.0, 2.4, uRise)) - (1.0 - uRise) * vec2(t * 0.8, -t * 0.5));
  float lick = smoothstep(0.28, 0.92, n1 * 0.66 + n2 * 0.34);
  float reach = uCrown * mix(1.0, pow(up, 2.2) * 1.5, uRise) * (0.18 + lick);
  // Rising flames also lean and narrow.
  vec2 q = p;
  q.x += (n1 - 0.5) * 0.55 * uRise * uCrown * smoothstep(0.0, 1.8, p.y);
  q.x *= 1.0 + 0.55 * uRise * uCrown * smoothstep(0.5, 2.2, p.y);
  float e = length(q);
  float edge = 1.0 + reach - e;           // > 0 inside the fire
  float ball = 1.0 - r;

  // The plasma on the ball, bulging towards the viewer.
  float z = sqrt(max(1.0 - min(r * r, 1.0), 0.0));
  vec2 s = p / (0.55 + z);
  s = turn(uSwirl * (2.6 * (1.0 - min(r, 1.0)) + t * 0.55)) * s;
  float w1 = noise(s * uGrain + vec2(t * 0.22, -t * 0.34));
  float w2 = noise(s * uGrain * 1.9 + vec2(w1 * 2.4 - t * 0.2, w1 * 1.7 + t * 0.28));
  float plasma = w1 * 0.55 + w2 * 0.45;

  // Heat: hot in the middle, stirred by the plasma; the flames cool on the way out.
  float heat = mix(0.62, 1.02, z) * step(0.0, ball) + step(ball, 0.0) * 0.62 * clamp(edge / max(reach, 0.05), 0.0, 1.0);
  heat += (plasma - 0.5) * 0.75 * smoothstep(1.15, 0.6, r) + uHeat;
  heat -= uSwirl * smoothstep(0.62, 0.12, r) * 1.15;
  float crack = 1.0 - smoothstep(0.015, 0.09, abs(w2 - 0.5) * (0.6 + 0.8 * w1));
  heat = mix(heat, 0.12 + 0.24 * z + crack * (0.75 + 0.25 * sin(t * 1.7 + w1 * 6.0)), uCracks);

  float k = 0.035;
  vec3 c = mix(uDeep * 0.45, uDeep, smoothstep(0.08 - k, 0.08 + k, heat));
  c = mix(c, uMid, smoothstep(0.34 - k, 0.34 + k, heat));
  c = mix(c, uHot, smoothstep(0.62 - k, 0.62 + k, heat));
  c = mix(c, uCore, smoothstep(0.88 - k, 0.88 + k, heat));
  float a = smoothstep(-aa, aa, edge);

  // A star's rays: thin blades of different lengths that slowly turn.
  if (uRays > 0.0) {
    float ang = atan(p.y, p.x) + t * 0.12;
    float n = 12.0;
    float cell = floor(ang / 6.2831853 * n + 0.5);
    float off = abs(ang - cell * 6.2831853 / n) * r;
    float len = 1.0 + uRays * (mod(cell, 2.0) < 0.5 ? 1.0 : 0.52) * (0.86 + 0.28 * noise(vec2(mod(cell, n) * 3.7, t * 0.9)));
    float blade = 0.11 * pow(max(1.0 - r / len, 0.0), 0.85);
    float ray = smoothstep(-aa, aa, blade - off) * step(r, len);
    c = mix(mix(uMid, uHot, clamp(1.6 - r / len * 1.6, 0.0, 1.0)), c, a);
    a = max(a, ray);
  }

  float far = max(r - 0.7, 0.0);
  float halo = exp(-far * far * 2.1) * 0.42 * uGlow * (0.9 + 0.2 * noise(vec2(t * 1.3, 3.0)));
  vec2 b = abs(FlutterFragCoord().xy / uSize - 0.5) * 2.0;
  halo *= smoothstep(1.0, 0.72, max(b.x, b.y));
  fragColor = vec4(c * a + uMid * halo * (1.0 - a), a + halo * 0.4 * (1.0 - a));
}
